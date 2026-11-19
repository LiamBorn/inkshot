# Stage 4: GameplayHUDNew's non-Final designs out (2026-10-28)

Local files only (no Studio). Checksums are `(h*31+byte) % 2^32`, as in STRIP.md. Every before/ copy matches the 02:27Z
dump (`dump/stage3/src`) byte for byte: GameplayHUDNew 93357 / 3962750928 and MatchHud 149188 / 2831466986, as briefed.
Edit scripts: `edits/GameplayHUDNew.py`, `edits/MatchHud.py`, `edits/GameplayHUDNew_spec.py`. Apply only them:
`python3 -I tools/patch_stage.py stage4 GameplayHUDNew MatchHud GameplayHUDNew_spec`.

## Files written to `after/`
| Script | Before (bytes / checksum / lines) | After | Change |
|---|---|---|---|
| `MatchHud.Screens.GameplayHUDNew` | 93357 / 3962750928 / 2569 | 55292 / 2992124561 / 1428 | -38,065 B: the HUDNew top, the key rows, the coin lines, the plates, the picture bar's crop, flagLine / FlagRest |
| `UIController.MatchHud` | 149188 / 2831466986 / 3413 | 148374 / 2521374069 / 3381 | -814 B: the D20 flag call-out, the Emote / Melee clicks |
| `Tests.Hud.GameplayHUDNew.spec` | 24034 / 4064944273 / 521 | 28926 / 3175282322 / 632 | 8 -> 10 cases: 2 retargeted, 1 renamed, 2 added |

**Not written** (checked, no change needed):
- `Tests.Hud.GameplayHUDCards.spec`: binds GameplayHUDNew only on the live card template. `Inspect().SlotStyle` is still
  "Cards" and `SlotCount` is still 3 there. The "nil without SlotStyle Cards" case calls `Cards.new` directly.
- `Tests.CrossPlatform.TouchLayout.spec`: reads no removed symbol. On Final the coin feed was hidden at the end of every
  Step before and still is, so `FINAL_PARTS`' CoinFeed is still skipped. The non-Final branch of `withLiveTouchHud` never
  runs on the live template; on a no-Design template it still binds, and the hidden parts count as nothing.
- `Tests.SuperJump.Map.MapHint.spec`: measures the template's GunSlots itself and reads only `GameplayHUDNew.TouchSlots`
  (kept).
- `Tests.Hud.HudCues.spec`: counts HudKeycaps' caps; HudKeycaps is untouched.
- `Tests.Hud.FinalHud.spec`: it checks the Final binding, the ModeLabel hidden, MapAndKeys, and the warnings / map /
  Touch steps. All of these are on paths that did not change. The `NEW` part list is the template's (hands-off).
- Trythis, Cards, Final (read-only) and every other file. I staged nothing with `stage_before.py`.

## The audit's list, checked item by item (report/OLD_BRANCHES.md §14)
Every line range matched the 93357-byte file. What I found beyond the list (all of it reached only by the same old paths):
1. **HUDNew base top (:283-330, :409-420, :835-906, :1352-1703): confirmed.** It also takes:
   - the bind code: the `_top` field (set, never read), the roster / Points binding loops (:1117-1132), and Leading's home
     and rotations (:1087-1096);
   - Step's Points map hide (:2397-2401) and Reset's card / Points / Leading / clock lines;
   - the helpers only it used: `inkGradient`, `outBack`, `inherit` (shared with the coin lines), `inkParts`, `sides`,
     `designRect`, `placeLead`;
   - the constants and records: `CardGreyIn/Out`, `EnemyHpWindow`, `CardsPerTeam`, `LeadOverlap`, `YELLOW`, `CLOCK_RED`,
     `CARD_GREY`, and the `Card` / `Points` types.

   On Final, `trythis` is true, so `_lead` / `_cards` were empty. The template has no `Top`, `AllyPoints` or
   `EnemyPoints`, so `_score` / `_clock` / `_time` / `_points` were nil or empty.
2. **HUDNew coin lines (:152-154, :369-373, :1133-1141, :1724-1761, :1764-1800): confirmed**, plus `CoinLife` / `CoinStep`
   / `CoinMax`, the `CoinLine` type, the `_coinFeed` / `_coinProto` / `_coinHome` / `_coins` / `_coinCount` fields and
   Destroy's `table.clear(self._coins)`.
   - On Final, `OnReward` returned at :1722, and the "coins" stage was `if fin == nil` (a no-op).
   - The template's CoinFeed has Unit / Bonus / Hist rows and no Line1 / Line2, so no prototypes were bound. Its Line1 /
     Line2 live in `CoinFeedOld`, which GameplayHUDNew never read.
   - Two other templates used these lines: TrythisCards and TrythisPlates (Design "Trythis", no Final), not just HUDNew.
3. **Plate gun row (:269-281, :1142-1169, :2005-2115): confirmed.**
   - Also: `SlotIdle` / `SlotHeld` / `SlotGap` / `SlotSpring`, `NameFade`, the `Slot` type, the `_slotsHome` / `_slots` /
     `_numbers` / `_held` fields, the plate path's name cross-fade fields (`_nameText` / `_nameTier` / `_nameNext` /
     `_nameAt`), and the plate icon clears in Reset / Destroy.
   - On Final: `for index = 1, if cardRow then 0 else 3` bound nothing, and stepSlots returned at :2003.
   - Kept, because Cards uses them: `showName`, `fitGlow`, `glowBox` / `GlowPad`, `slotWeapon`, `keyText`, `itemName`,
     `tierOf`, `TouchSlots`, and the bind-time hide of the WeaponName states (:1170-1180, live on Final).
4. **Old KeyBar rows (:1232-1259, :2314-2352) and the non-Trythis stages (:2428-2442): confirmed.**
   - Also: `getText`, the `Key` type, `_keys` / `_keyBar` / `_keyBarPose`.
   - KEY_FALLBACK's Emote / Drop / Melee / Menu rows (:164-167): only stepKeys asked for those actions. Trythis' hints
     ask for Settings / Scoreboard / SubWeapon / Lobby, Cards for Slot1-3, and the abilities for Special / SubWeapon /
     Ability2. The Settings / Special / SubWeapon / Ability2 rows stay.
   - The stage lists are now one list (see "Step" below).
5. **`flagLine` + FlagRest (:155-161, :375-392): confirmed.** In today's MatchHud the call-out sits at **:2264-2275**.
   - It is reached only on a Layout "GameplayHUDNew" template. On Final, a Flag\* banner returns earlier, at :2260-2263.
   - So on Final the branch only ever got a nil back from flagLine, for a banner whose id isn't Flag\*; then it fell
     through to the toast, as it does now.
   - `Announce.FlagRest` / `Announce.flagLine` are Final.Announce's own copies (untouched; their comments name
     GameplayHUDNew's).
6. **Picture HP bar's Crop path (:332-346, :1097-1107, :1827-1832): confirmed.** The picture bar also had:
   - the `self._fillCrop == nil and not fillBar:IsA("ImageLabel")` terms at :1110;
   - the ImageLabel tint at :1850-1851.

   Only an ImageLabel fill reached them (the PictureHpBar backup and the raw Figma import). On FinalV1 the Fill is a
   Frame and its UIGradient is named "UIGradient"; there is no "Crop".
7. `OUTLINE` (:99) was already unused before this stage (checkers flag it in before/); it is removed.

## GameplayHUDNew: what changed (before line numbers)
| Lines | Bytes | What |
|---|---|---|
| 2-56 | 5365 -> 5278 | Header rewritten: the binder of the Layout "GameplayHUDNew" template. On Final it covers: Final's parts and events, Trythis' map + keys, Cards; the parts drawn here (Player, WeaponName states, Abilities, Version, ModeLabel kept hidden) and the map rule. Plus the dated stage-4 paragraph: what went, and what an old template gets. The API list gains OnEvent; Pure lists what is left. |
| 93-99 | 416 -> 322 | YELLOW, CLOCK_RED, CARD_GREY, OUTLINE out (dated note); RUNTIME, WHITE, REFUSED_RED stay |
| 104-115 | 609 -> 242 | the roster / plate / coin-line tuning numbers out (dated note); CritAt / TrailHold / TrailRate / Cooldown / TouchSlots / TouchAbilities stay |
| 152-167 | 994 -> 365 | CoinWords, COIN_ICON, FlagRest out; KEY_FALLBACK loses Emote / Drop / Melee / Menu (comment says who reads the rest) |
| 269-347 | 3264 -> 211 | slotLayout, rosterSlots, LeadOverlap / leadSpot, cropSequence out; one dated note lists them + coinText / flagLine |
| 369-393 | 970 -> 0 | coinText, flagLine |
| 409-420 | 380 -> 0 | inkGradient, outBack |
| 443-464 | 712 -> 0 | inherit |
| 496-499 | 134 -> 0 | getText |
| 552-564 | 390 -> 0 | inkParts |
| 582-641, 672-685 | 1336 -> 0 | the Card, Points, Slot, Key and CoinLine records |
| 698-763 | 1480 -> 586 | Fields: the 40 old fields out (listed under "Grep results") |
| 835-907 | 2013 -> 0 | CARD_KEYS, bindCard, bindPoints |
| 994-1059 | 1784 -> 722 | new(): the same fields out of the table |
| 1069-1116 | 1813 -> 945 | new(): the clock / score / time / key bar / Leading! poses, slotsHome, Leading!'s home and rotations, the Crop loop out. One bar path: `if fillBar ~= nil then` (the pills' sizing, unchanged inside) |
| 1117-1169 | 1808 -> 518 | new(): the roster / Points / coin-prototype loops and the plate loop out; the card-row detection stays. Its warning now says the gun row "stays hidden" instead of "the guns stay still" (no spec reads it) |
| 1232-1290 | 1615 -> 973 | new(): bindKey + the four HUDNew rows out; `if not trythis then … else Trythis.new end` -> `if trythis then Trythis.new end` (the Trythis.new call is byte-identical) |
| 1317-1326 | 371 -> 1501 | new(): after the card row, the parts nothing draws any more are hidden once (Decision 1) |
| 1342-1707 | 14858 -> 270 | the "top" steps section (sides, stepClock, cardInk, stepCards, designRect, placeLead, SPRAY, stepPoints) out; one section header |
| 1717-1801 | 2994 -> 471 | OnReward: `if self._final ~= nil then self._final:OnReward(lines, now or self._now) end` (the same call as before on Final); stepCoins out |
| 1827-1832 | 259 -> 0 | stepPlayer: the Crop writes |
| 1850-1851 | 174 -> 0 | stepPlayer: the picture fill's ImageColor3 tint |
| 1996-2115 | 4413 -> 475 | stepSlots: the card row only (no card row: return). The cards branch is unchanged: `setScale(self._slotsPose, 1)`, `cards:Step`, Inspect |
| 2314-2353 | 1338 -> 0 | stepKeys |
| 2388-2442 | 2522 -> 1967 | Step: the coin feed leaves the map rule; the Points map hide goes; one stage list (trythis, final, player, slots, abilities, version), each binder's stage a no-op without it |
| 2452-2493 | 877 -> 176 | Reset: `_hp` / `_hpShown` / `_trailShown` and the abilities loop stay; the cards / Points / coin lines / clock / held / Leading! / name / plate resets go |
| 2510-2514 | 220 -> 173 | Inspect: no own Time / CardCount / KeyCount (Trythis still sets them); `SlotCount` 3 or 0, `SlotStyle` "Cards" or nil (no "Plates") |
| 2552-2556, 2566 | 166 -> 15 | Destroy: the plate icon clears and `table.clear(self._coins)` |

## MatchHud: what changed (before line numbers)
| Lines | Bytes | What |
|---|---|---|
| 101 | 102 -> 307 | header, the 10-19 hook list: "the flag call-out stays as it is" + a dated parenthesis (gone; Final's plate / the toast) |
| 688-690 | 334 -> 419 | gameplayNewActions' doc: Slide alone; dated line "Emote and Melee went with the GameplayHUDNew key rows, their last buttons" |
| 724-731, 740-747 | 417 -> 0 | the `Emote` and `Melee` clicks. Their only callers were the HUDNew KeyBar.EmoteBtn / MeleeBtn (bindKey); GameplayNew's buttons went in stage 1. MobileController's EMOTE / MELEE touch buttons press InputController actions, not this table |
| 762-763 | 188 -> 203 | hudNewActions' doc: its Emote went (dated) |
| 780-787 | 172 -> 0 | hudNewActions' Emote override (`input:PressEmote()`) |
| 2258-2275 | 1154 -> 624 | the D20 call-out (`hudGui`, flagLine, `TeamCallout`) out; the Final N9 return stays byte-identical, and its comment gains a dated sentence |

Kept in MatchHud: the `GameplayHUDNew` require (`.new`); the D12 points-feed stand-down (live on Final); the board hook;
`BoardOpen` / `LobbyText` / `LobbyTone` in the Step info (Trythis reads them); `gameplayNewActions` itself (Slot / Special
/ Settings / Board are live; Inspect / Reload / Slide have been dead since stage 1, see "For the coordinator").

## Decisions
1. **What a non-Final template gets: the shared parts work, and what nothing draws any more is hidden at bind (no errors,
   nothing half-drawn).**

   I simulated the bind on the backed-up templates (their trees read from the .rbxm with a Visible-reading copy of
   `tools/rbxl_dump.js`). Every old part below is authored `Visible = true`, so without the hiding it would show its
   Figma placeholder.

   | Template | Gets | Hidden at bind |
   |---|---|---|
   | HUDNew (no Design, plates) | HP bar, abilities, version line, map rule, ModeLabel hidden; GameplayScreen's parts as before | Top.Score / Top.Ally / Top.Enemy, AllyPoints, EnemyPoints, Leading, KeyBar.BoardBtn / MeleeBtn / EmoteBtn / MenuBtn, CoinFeed, GunSlots |
   | TrythisCards (Design Trythis, cards) | as before, minus the coin lines: Trythis' full top bar, badges, round map and key hints; the cards, HP bar, abilities, version | CoinFeed |
   | TrythisPlates (Design Trythis, plates) | as TrythisCards, without a gun row | CoinFeed, GunSlots |
   | FinalV1 / FinalV2 (Design Final, cards) | unchanged | nothing (none of the listed parts exists; CoinFeed and GunSlots are bound) |

   What else these templates get:
   - **Coins:** OnReward reaches only the Final binder. MatchHud's "+5p" side feed stays off on every GameplayHUDNew
     layout (D12), so no coins show at all on a non-Final template.
   - **Flag banners:** on any non-Final template they get the server's toast text, as before 10-16. On a strip feed
     they also get the event row (both unchanged).
   - **Inspect():** `Design` is "GameplayHUDNew" (no Trythis or Final), `SlotStyle` is nil and `SlotCount` is 0
     without the card row.

   I picked "hide what isn't drawn" over the other two options:
   - **"Treat it as Final":** a no-Design template would bind Final and Trythis MapAndKeys. Final's children build any
     missing part at runtime, over the HUDNew parts left as drawn.
   - **"Return nil":** no binder at all, so every HUDNew part stays as drawn.

   **Why once at bind and not every Step:**
   - GameplayScreen's `SetMapOpen` toggles `Top` and `_showParts` toggles `KeyBar`, but only those two frames, never what
     is in them. So the hidden Top children and KeyBar rows stay hidden.
   - I grepped the dump: no other code writes Visible on AllyPoints / EnemyPoints / Leading / CoinFeed / GunSlots / Top.*
     / KeyBar.*Btn. HudMotion only writes its Shine overlays; HudKeycaps moves caps.
   - GameplayHUDNew's own map rule no longer lists the coin feed. A hidden GunSlots is dropped from `_slotsFrame`, so the
     rule never shows it again.
   - The new spec case runs GameplayScreen beside the binder through a map open / close to prove this.

   **The next stage (Trythis' full top bar):** Design "Trythis" keeps Trythis' own parts here. That stage can extend the
   same bind-time list (Top, Leading, LeadingR, the hints) or bind Design "Trythis" like Final.
2. **The per-frame `CoinFeed.Visible` write (finding 4): removed, with the HUDNew coin lines.**
   - **Before:** GameplayHUDNew's map rule wrote CoinFeed `true` every frame the map was closed (`false` on open), and
     Final.Coins' stepFeed wrote it back to `false` in the same Step. That was two writes a frame, with nothing visible
     in between (the same thread, before render).
   - **After:** CoinFeed is out of the map rule. Final.Coins hides the box at bind (and every part in it) and re-checks it
     every Step. Its `setVisible` compares first, so it writes nothing. CoinFeed stays hidden on Final from bind on, with
     zero writes a frame.
   - **Still in the map rule:** Player, GunSlots, Abilities, Version, KillFeed, byte-identical.
   - **Without Final:** GameplayHUDNew hides CoinFeed once at bind (Decision 1).
   - **Proof:** the new spec case counts `GetPropertyChangedSignal("Visible")` on CoinFeed through 90 Steps with the map
     closed / open / closed. It expects 0, and expects the other five to hide and come back.
3. **The picture HP bar.** Every Fill now takes the pills' path:
   - It is sized by width from the track's left edge.
   - Its first UIGradient is painted by fillColors. The Crop gradient is no longer driven, and the ImageLabel tint is gone.

   On Final this is the same write for write: the Fill is a Frame, the condition was already true, and `_fillPaint` was
   already set. A pre-10-18 picture bar (`PictureHpBar`, `gameplay_hud_new/build/lead/code/fix7_rollback.lua`) would:
   - squash its picture rather than crop it;
   - get its Crop gradient (authored Transparency `[[0,0],[1,0]]`, read from the .rbxm) painted in the HP colours.

   It still drains, and the trail too, so nothing is stuck at full.

   I removed the `not IsA("ImageLabel")` / tint terms although the brief listed only the Crop ranges. Without the crop,
   they would leave a picture bar always full, which is half-drawn.
4. **new()'s guard is unchanged:** nil without `Abilities.AbilityX`, or without `AllyPoints` and no Design "Trythis" /
   "Final" (with the Trythis module).
   - Every template on a GameplayHUDNew layout passes, exactly as before. HUDNew is known by its AllyPoints.
   - Dropping the AllyPoints term would bind any no-Design template; MatchHud only binds this on Layout
     "GameplayHUDNew", so the term changes nothing real. I kept it to keep behaviour identical.
5. **Inspect.**
   - **Removed** (only GameplayHUDNew.spec's removed parts read them; on Final none existed or Trythis overrode them):
     `ClockColor`, `Points`, `Coins`, `BoardOpen`, and the own `Time` / `Cards` / `Keys` / `Leading` / `CardCount` /
     `KeyCount`.
   - **Trythis still sets** `Time` / `Cards` / `Keys` / `Leading` / `CardCount` / `KeyCount` when it is bound, so Final
     reads the same.
   - **`SlotStyle`** is "Cards" or nil (never "Plates"); **`SlotCount`** is 3 or 0.
   - **No reader is affected:** the polish snippets and the stage kit read `Design`, `Final.*` and `Abilities.G/X`.
6. **MatchHud's Emote / Melee clicks out (dead with the HUDNew rows).**
   - Inspect / Reload / Slide have been dead since stage 1 (GameplayNew's buttons) and are not "these designs", so I left
     them and listed them for a later tidy.
   - StripFeed.spec (not mine) needs Lobby / SubWeapon / Settings / Board, which are all kept.
7. **`_slotsPose` stays.**
   - On Final it is created at bind (an inert `HudNewPose` UIScale under GunSlots, Scale 1) and `setScale(…, 1)` never
     writes. Removing it would change the runtime instance tree, so for write-for-write I kept it.
   - A later tidy can drop it.

## Live behaviour verified untouched, and how
**Function by function** (`scratchpad/stage4/funcs.py`, top-level functions by exact text):
- **43 functions are byte-identical before and after:** OnEvent, Refused, SlotPressed, SlotRefused, fillColors,
  glowBox, grenadeOf, healthColor, liquidLevel, tierOf, abilityIcon, act, bindAbility, button, config, darken, fitGlow,
  imageAlpha, itemName, keyText, kick, labelsOf, leftEdge, lighten, makeCards, mark, optional, outCubic, pose, pour,
  requireSibling, scaleOf, setColor, setScale, setText, setTier, showName, slotWeapon, snapshot, stampAt, stepAbilities,
  stepVersion, textAlpha.
- **They cover:**
  - the abilities row with Final's ready banner;
  - the card-row glue: makeCards' Lib is the same object shape;
  - the name states (showName / fitGlow), the version line, keyText with KEY_FALLBACK's kept rows, tierOf / itemName /
    slotWeapon, healthColor / fillColors;
  - OnEvent to Final.
- The Trythis.new and Final.new calls are byte-identical inside new().

**8 changed functions**, each traced on the live Final template (Design "Final", Trythis present, card row bound, no
Top / AllyPoints / EnemyPoints / Leading, Fill a Frame without Crop, CoinFeed without Line1 / Line2):
- **`new`:** the same reads and the same instance writes, in the same order.
  - UIScales created: Player.HudNewPose, GunSlots.HudNewPose, Abilities.HudNewPose, Player.Cur.HudNewPop. The removed
    `scaleOf` calls all had a nil part on Final.
  - WeaponName states hidden + cleared; abilities, hooks, Trythis (MapAndKeys), Final, Cards bound as before.
  - The new hide list resolves to `AllyPoints` / `EnemyPoints` only (absent), so it makes 0 writes.
  - Removed code on Final: lookups returning nil, loops over `{}` / `0`, and field defaults nothing read on Final.
- **`Step`:** the stage order on Final is trythis, final, player, slots, abilities, version.
  - Before, the same order had a "coins" stage after final that was `if fin == nil` (a pcall'd no-op).
  - The map rule is the same minus CoinFeed (Decision 2). The Points hide looped over `{}`. The ModeLabel hide is
    byte-identical.
- **`OnReward`:** `self._final:OnReward(lines, now or self._now)`, the same arguments as `at = now or self._now`.
- **`stepPlayer`:** the removed lines were `_fillCrop` / `_trailCrop` writes (nil on Final) and the ImageLabel `elseif`.
  On Final `_fillPaint` is set, so the first branch always ran.
- **`stepSlots`:** the cards branch is byte-identical; only the plate path after its `return` went.
- **`Reset` / `Destroy`:** the removed lines were field resets and loops over empty tables on Final.
- **`Inspect`:** the same values on Final (Decision 5).

**MatchHud** (3 changed functions):
- `_onEvent`: the Final N9 return is unchanged, so a Flag\* banner on Final is handled exactly as before. Any other
  banner reaches the toast, as it did after flagLine returned nil.
- `gameplayNewActions` / `hudNewActions`: they lost two keys that nothing calls.

**The template facts used:**
- Mostly `backup/templates/GameplayHUDScreen_FinalV1.rbxm` (1,044 instances), read with the scratchpad's tree dump and a
  Visible / Transparency reader.
- The 00:16Z dump's list of the live `Screen`'s children: the same as FinalV1's plus XPFeed. There is no Top /
  AllyPoints / EnemyPoints / Leading, and GunSlots says SlotStyle "Cards".

**The specs that run these paths, all unchanged except GameplayHUDNew.spec:**
- FinalHud.spec: binding, MapAndKeys hints + map, the warning-free run through intro / score / streak / ready / overtime /
  map / Touch, nothing left behind;
- GameplayHUDCards.spec: through GameplayHUDNew;
- FinalXPFeed.spec: Final on the template;
- TouchLayout.spec: stepFinal;
- GameplayHUDNew.spec: the gun row, 2 fps, cooldowns, the HP bar, nothing left behind.

## Grep results (code only, comments / strings stripped: `scratchpad/stage4/greps.py`)
**after/: 0 hits** in all 3 files for every removed name:
- exports: CardGreyIn, CardGreyOut, EnemyHpWindow, CardsPerTeam, SlotIdle, SlotHeld, SlotGap, SlotSpring, NameFade,
  CoinLife, CoinStep, CoinMax, CoinWords, FlagRest, slotLayout, rosterSlots, LeadOverlap, leadSpot, cropSequence,
  coinText, flagLine;
- locals: YELLOW, CLOCK_RED, CARD_GREY, OUTLINE, COIN_ICON, inkGradient, outBack, inherit, getText, inkParts, CARD_KEYS,
  bindCard, bindPoints, sides, stepClock, cardInk, stepCards, designRect, placeLead, SPRAY, stepPoints, stepCoins,
  stepKeys, bindKey;
- types: Card, Points, Slot, Key, CoinLine;
- fields: _top, _score, _scorePose, _clock, _clockPose, _time, _timePose, _timeKey, _timeSec, _timeAt, _cards, _points,
  _lead, _leadPose, _leadHome, _leadSide, _leadAt, _leadFrom, _leadBg, _leadLabel, _leadBgRot, _leadLabelRot, _coinFeed,
  _coinProto, _coinHome, _coins, _coinCount, _fillCrop, _trailCrop, _slotsHome, _slots, _numbers, _held, _nameText,
  _nameTier, _nameNext, _nameAt, _keys, _keyBar, _keyBarPose.

**The whole dump** (minus CoreGui and GameplayHUDNew.lua itself), exports as `.Name` / `["Name"]`:
- `slotLayout`, `rosterSlots`, `leadSpot`, `cropSequence`, `coinText`: only GameplayHUDNew.spec :412-460 (rewritten).
- `flagLine`:
  - MatchHud :2267 (removed);
  - GameplayHUDNew.spec :464-476 (rewritten);
  - otherwise Final.Announce's own `Announce.flagLine` (Announce :420 / :1643, FinalAnnounce.spec :201-267).
- `FlagRest`: only `Announce.FlagRest` (Announce :139 / :421 / :1630).
- `CardGreyIn` / `CardGreyOut` → `GameplayScreen.CardGreyIn/Out`; `EnemyHpWindow` → `Trythis.EnemyHpWindow`; `NameFade` →
  Top3Screen / MarkerMotion fields. All are other modules' own.
- `CardsPerTeam`, `SlotIdle`, `SlotHeld`, `SlotGap`, `SlotSpring`, `CoinLife`, `CoinStep`, `CoinMax`, `CoinWords`,
  `LeadOverlap`: 0.

**Locals, types and fields** are module-private. The dump hits for `_slots` / `_cards` are VoterIcons, MapVotingScreenV2
and PaintRenderScheduler's own fields.

**Removed Inspect fields** (Time, CardCount, KeyCount, ClockColor, Cards, Points, Leading, Coins, Keys, BoardOpen,
"Plates"):
- No reader of GameplayHUDNew's Inspect uses them. FinalHud.spec's `tr.CardCount` is Trythis' own Inspect; FinalRoster's
  `i.Cards` is Roster's.
- 0 hits in `build/polish/playtest/snippets.lua`, `strip/playtest/kit.lua` and `PT_PolishRunner.lua`.

**MatchHud removals:**
- `hudGui` was local to the D20 branch.
- `Emote` / `Melee` / `PressEmote`: no other reader of the action table. `InputController:PressEmote` and
  `FlagCarry.Hint` now have no caller in game code (see "For the coordinator").
- `TeamCallout`: HudCallouts' method is now called only by FinalAnnounce.spec :1199 / :1467.

**Structural checks** pass on all 3 after files:
- `scratchpad/luacheck.py` (blocks / brackets / indentation);
- `scratchpad/unused.py` (unused locals);
- `scratchpad/coins_stage3/coinscheck.py` (blocks, brackets, free names, unused top-level locals).

Negative controls (`scratchpad/stage4/neg/`) are caught:
- a missing `end`: luacheck + coinscheck;
- `stepCoins` called after removal: free name;
- a stray `YELLOW` local: unused;
- a stray `(`: both.

## Spec: Tests.Hud.GameplayHUDNew.spec (8 -> 10 cases; Hud/ +2)
| Lines | What |
|---|---|
| 20 | header: a dated stage-4 sentence |
| 22, 45 | + `LogService`, + the `GameplayScreen` require (the no-Design case) |
| 143-146 | `step()` takes an optional `mapOpen` (all callers unchanged) |
| 162-165, 183-193 | the held-gun case: asserts SlotStyle "Cards", the card sizes only; the plate branch (110 / 100, the Numbers ZIndex) out |
| 236 | the 2 fps case: `CARD_HELD` only |
| 366-367 | + 2 cases after "leaves nothing behind" |
| 404-477 | the pure-helpers case: tierOf / liquidLevel / glowBox kept verbatim; slotLayout / cropSequence / rosterSlots / leadSpot / coinText / flagLine checks out; + a check that those 6 exports are nil |

**Removed (1):** "pure helpers: tiers, slot layout, crop, liquid level, coin text, flag call-outs" (renamed, below).

**Changed, same name (2):**
- "the held gun is 110 (a card 144), the others 100 (a card 115; right edge fixed), its name in its tier; numbers / badges
  sit on top".
  - The plate branch never ran on the live template; it now asserts the card row.
  - The title keeps "110 / 100" to avoid a rename.
- "(playtest) at 2 fps the slots stay finite and settle; texts dimmed mid-fade come back to their authored look".

**Added (3):**
- "pure helpers: tiers, liquid level, a name's glow box": the rename of the removed case, its kept checks + the 6 nils.
- "(2026-10-28) the open map hides the HP bar, gun row, abilities, version and kill feed; the coin feed stays hidden,
  never written". Runs on the live template:
  - 0 Visible changes on CoinFeed over 90 Steps (closed / open / closed);
  - Player / GunSlots / Abilities / Version / KillFeed are all true, then all false, then all true.
  - It would fail on the before code: there were 2 writes a frame.
- "(2026-10-28) a template without Design (the 10-16 HUDNew) binds safely: what nothing draws any more stays hidden; the
  HP bar, abilities and version work". The setup:
  - a copy of the live template without Design and without GunSlots' SlotStyle;
  - Top.Score / Ally / Enemy, AllyPoints, EnemyPoints, Leading, CoinFeed.Line1 / Line2 and KeyBar Melee / Emote / Menu
    added as visible Frames (BoardBtn reused);
  - GameplayScreen and GameplayHUDNew stepped as MatchHud does, with SetMapOpen.

  It checks:
  - it binds;
  - Design is "GameplayHUDNew", with no Trythis / Final, SlotStyle nil and SlotCount 0;
  - none of those parts (nor CoinFeed / GunSlots / ModeLabel) is on screen, before and after a map open / close. Top
    itself is shown again by GameplayScreen;
  - OnReward makes nothing;
  - the HP width is 0.64 x the track's scale (1e-4);
  - X is Rare, Z is SOON, and the version line is "v…";
  - no "[GameplayHUDNew" warning, and no HudNewRuntime left after Destroy.

**Unchanged (5):**
- "10 s cooldowns…";
- "(user) the HP bar is Figma's 1042:600…";
- "leaves nothing behind";
- "(user) the incoming-damage arc…";
- "pure helpers: share, lead side, fill spans, clock roll, RichText strokes, the sweep, curves" (Trythis).

## Risks
- **Not compiled or run here.** The Studio compile + the Hud/ / CrossPlatform/ / SuperJump/ runs are the real check.
  Expect Hud/ +2 (GameplayHUDNew.spec 8 -> 10, one of them a rename); every other spec's cases are unchanged.
- **The live template's deep tree isn't in any dump.** I used FinalV1's backup plus the 00:16Z list of Screen's children.
  FinalV2 is FinalV1 + XPFeed + attributes; the lead's later 2 descendants (1,074 -> 1,076) are unknown to me.
  - If they added a `Top`, `AllyPoints`, `EnemyPoints`, `Leading` (or a `CoinFeed.Line1`), the Final path is unaffected:
    the HUDNew hides only run without Trythis, and CoinFeed is Final.Coins'.
  - Only `AllyPoints` / `EnemyPoints` would now be hidden at bind on Final.
- **New spec assumptions:**
  - The map-rule case needs Final.Coins to keep never showing the coin feed (true in stage 3's Coins).
  - The no-Design case steps GameplayScreen on a no-Design copy. GameplayScreen only special-cases Design "Trythis", so
    it runs its Final-template path.
  - `Hp.Width` assumes `Store` defaults Alive to true, as the HP case already does.
- **Edge behaviour changed only on failure paths:**
  - A Final template whose Cards module is missing or fails now hides GunSlots. Before, the card art stayed as drawn,
    positioned by the plate code.
  - A Final template whose Final binder fails now hides CoinFeed. Before, the map rule showed its empty box.
- **Rollbacks that now give less:**
  - `gameplay_hud_trythis/build/lead/rollback.lua` (HUDNew): no top bar / scores / coin lines / key rows / gun row.
  - `gameplay_hud_trythis/build/weapons/rollback.lua` (TrythisPlates): no gun row, no coin lines.
  - `final_gameplay_hud/build/lead/rollback.lua` (TrythisCards): no coin lines; CTF banners show as toasts.
  - `gameplay_hud_new/build/lead/code/fix7_rollback.lua` (picture bar): squashed rather than cropped.

  CHANGES.md §7 or the lead's record should say so.
- **Seen, not changed (not old-design code):**
  - stepPlayer's `local player, home = self._player, self._playerHome` shadows the bar's `home`, so `Inspect().Hp.Native`
    reports the Player frame's home, not the bar's. It is true on Final either way.
  - `_serverNow` is written and never read.

## For the coordinator / the polish lead / later stages
1. **HudScreens.spec (the lead's): no change needed.** In the 02:27Z dump it reads no GameplayHUDNew symbol (only
   GameplayScreen's FeedLook). If its newer copy calls `GameplayHUDNew.flagLine` / `coinText` / `cropSequence`, or reads
   `Inspect().Coins` / `.Points` / `.Keys` / "Plates", it would need a change. I can't see that copy.
2. **No caller in game code any more** (later stages / owners):
   - `HudCallouts:TeamCallout` (HudCallouts stage; FinalAnnounce.spec still calls it);
   - `InputController:PressEmote` and `FlagCarry.Hint` (InputController);
   - HudKeycaps' `KeyBar.MeleeBtn` / `EmoteBtn` / `MenuBtn` cap rows (no template has them; HudCues.spec counts 13 caps);
   - MatchHud's Inspect / Reload / Slide clicks (dead since stage 1).
3. **Final.Coins' every-Step `stepFeed` is now only a safety net.** Nothing shows the box any more. Keep it or drop it
   with Coins' next touch; its comments are stale (below).
4. **For the Trythis stage:** see Decision 1's last paragraph.

## Optional hunks (not applied: comments only, in files this stage doesn't push)
```diff
--- GameplayHUDNew.Final.Coins (stage3 after) :24-26
-	                  its Unit.Coin's picture (the flying coins') are read. It stays hidden: at bind with every part in it,
-	                  and at every Step (GameplayHUDNew shows it each frame the map is closed). A built one is an empty box
+	                  its Unit.Coin's picture (the flying coins') are read. It stays hidden: at bind with every part in it,
+	                  and checked at every Step (nothing shows it since 2026-10-28, stage 4). A built one is an empty box
--- GameplayHUDNew.Final.Coins :516
-		-- today's coin feed (Line1 / Line2 prototypes): GameplayHUDNew's; this one is built beside it
+		-- an old coin feed (Line1 / Line2 prototypes, the 10-16 HUDNew's; nothing draws it since 2026-10-28): this one is
+		-- built beside it
--- GameplayHUDNew.Final.Coins :966-969
--- (2026-10-28, old HUD cleanup stage 3) no coin line: the coin feed's box just stays hidden, as Style = "XP" had it since
--- 10-27. GameplayHUDNew shows it each frame the map is closed (its map rule) and Final steps this after that, so it is
--- hidden again here at every Step
+-- (2026-10-28, old HUD cleanup stage 3) no coin line: the coin feed's box just stays hidden, as Style = "XP" had it since
+-- 10-27. (stage 4) GameplayHUDNew's map rule no longer shows it: this is a check, it writes nothing
--- Tests.CrossPlatform.TouchLayout.spec :13
--- themselves are centred (GameplayHUDNew.Cards); a plate row (no SlotStyle) counts as its GunSlots box, as before.
+-- themselves are centred (GameplayHUDNew.Cards); a plate row (no SlotStyle) is hidden by GameplayHUDNew since 2026-10-28.
--- Tests.SuperJump.Map.MapHint.spec :12-13
-	cards, centred on GameplayHUDNew.TouchSlots (the box moves left by their offset from its centre); a plate row is
-	checked as before. (2026-10-20) The cards and the name at the binder's sizes (115 / 144, x1.15 of the template's).
+	cards, centred on GameplayHUDNew.TouchSlots (the box moves left by their offset from its centre); a plate row is
+	checked as before (GameplayHUDNew hides one since 2026-10-28). (2026-10-20) The cards and the name at the binder's sizes.
--- UIController.MatchHud (after) :2132
-		-- (2026-10-16, GameplayHUDNew D12) the same coins on the HUD's own coin feed (screens.GameplayNew:OnReward)
+		-- (2026-10-16, GameplayHUDNew D12) the same coins on the HUD (screens.GameplayNew:OnReward -> Final's XP Feed + coins)
--- InputController :42, :89 and InputController.FlagCarry :20: PressEmote / Hint "for the HUD's Emote / Drop button / B
--- hint": no HUD button calls them since 2026-10-28 (the HUDNew key rows went)
```
