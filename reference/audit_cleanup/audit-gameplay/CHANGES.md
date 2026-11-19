# audit-gameplay: shared + client gameplay fixes (2026-11-12)

Session "Audit fixes: shared + client gameplay". Findings: `findings/shared.md` (all but #2 #3 #6 #7 #8 #9 #17 #36 #38
#40 #43) and `findings/client_gameplay.md` (all; #4-#7 are notes for the server). Place WIP (Studio ids `000d6366-...`
until the 14:4xZ quit, `1402ce96-fd24-4559-9535-1f99d0f00095` after the reopen). Nothing published, no playtests
started, no instances deleted.

## Report (kept current)

Round 6 (11-14, window 01:34:35-01:38:35Z): LIVE in WIP, not published. #63: WeaponController's 1 Hz exclusion refresh
-> `WorldQuery.Watch` (signals; the same list); the other three polls stay with reasons. #69: 6 fonts -> FontFace (same
fonts), 2 RenderStepped -> PreRender (order-safe); the 4 IgnoreGuiInset swaps stay (the preflight showed IgnoreGuiInset
true does not set ScreenInsets None). #39: spec RequireCycles names the 3 known lazy cycles once per run and fails on a
new one (row R6-8). 6 scripts, 3 specs; 11 spec runs 1,457 passed, 0 failed. See "Round 6".

Round 5 (11-14 00:01-00:13Z, plus a 46 s spec window at 00:19Z): LIVE in WIP, not published. 28 scripts in three
all-or-none batches (A shared 15, B loading 3, C client 10) and 6 new specs. All bases were checked live first, and all
33 checksums (28 scripts + 5 specs) were checked live after; the sixth spec was checked when it was created. Specs:
13 runs, 1,618 passed, 0 failed, then StatusFromStage 2/0, Audit/Gameplay 71/0, Loading/LoadingV2 20/0. Five new
switches are unset (off = today's behaviour): SharedAuto, FireFollowsTier, CountSeconds, VoicePriority,
StatusFromStage. Rollback: `round5/rollback_round5.lua` (or the A/B/C parts), run before Round 4's. See "Round 5".
Switches on (00:22:57-00:24:08Z, the lead's ask under the user's "take the recommended option"): FireFollowsTier (R5-3),
VoicePriority (R5-5) and StatusFromStage (R5-6) are true; SharedAuto (R5-2) and CountSeconds (R5-4) stay off for the
phone / 30 fps look.
Fix (00:49:14-00:50:35Z, after the lead's full suite found 4 failures from my batches): shared#20 renamed back and closed
as not a bug (the six empty requests keep ClientReady, the shape their validators accept; Remotes is at its base again),
and cg#21's `effects:SetTier(graphicsTier())` line restored (the tier is kept inside graphicsTier). 4 scripts. Specs:
342 passed, 0 failed (the four that had failed included). See "Round 5", "Fix after the lead's full suite".

Remove Ranked (22:5xZ): LIVE. RankedController 2466693460 -> 2926302451 does nothing while audit-server's
RankedConfig.Enabled = false (live); spec Audit/Gameplay/RankedOff; Audit/Gameplay 43/0, Menus/RankedPanel 3/0; the Round 4
rollback covers it (12 edits). Round 5: the two CameraController switches are ON (R5-8, 22:58Z; their specs and
InputCamera 290/0 with them on); the rest of Round 5 is staged (see "Round 5").

Round 4 (2026-11-13 12:3x-13:44Z): LIVE in WIP. SplatPayout schema (client_ui_hud #13, with audit-server); cg#66 closed
(not a bug, verified both sides); the PC half of my 17 measure-first skips measured in one playtest (no PC fix needed;
the phone half owed with the numbers); shared#22, #31 closed (no grates or rails on any map); cg#45 closed (not a bug);
shared#24 and the view-gun dedupe built; cg#50 and cg#51 built behind default-off switches; Log LiveLevel (shared#34)
and the frozen UpdateLog (shared#39) built; the other decisions listed for the user. 11 scripts, 5 new specs, all green;
`round4/rollback_round4.lua` (tested). See "Round 4".

Skips re-read (2026-11-13 06:5xZ): one real bug among my skips qualified and is fixed: cg#52, the mouse button a key
capture took now also lets go when the window loses focus. KeyBindsController 1067045808 -> 426793604, with the new
spec Audit/Gameplay/KeyCaptureFocus: it failed 1/2 before the fix and passes 2/0 after. The other 57 skips stay, for
the reasons counted in "Skips re-read".

Dead specs (2026-11-13 06:1xZ): of my 23 candidate lines, 22 need no change: 21 are runtime-made and 1 is a live
absence check. 1 renamed thing was repointed in `SuperJump/Map/MapHint.spec` (3718660490 -> 3762735213), which passes
4/0/0. See "Dead specs".

Status (22:2xZ): everything is live and verified. Highs pushed 12:5xZ; the Medium batch (24 edits) and the 7 hot-file
hunks (OK'd by the weapon-inspect session) pushed 22:0x-22:1xZ in my lock window (taken 22:01:27Z), each through an
AgEdit dry run of the whole batch first; 5 new specs created; one existing spec updated (Maps/MapGeometry pinned the
old PaintFaces parse, shared#15). 36 edits in 34 scripts; `rollback.lua` covers all 36. Lock released 22:21:21Z.
D4 / shared#3: audit-server's exact hunks reviewed and OK'd (~22:4xZ, with one must: widen its window-3 live re-grep
to ServerScriptService + Tests; details in `d4_review_prep.md`); audit-server lands them in its window 3.

Every script changed (`before/` = pre-audit, `after/` = live; MatchTripController and MapController were edited twice,
the High step's copy is in `after/high/`):

| Script | before -> after (checksum, bytes) | findings |
|---|---|---|
| `ReplicatedFirst.LoadingScreen.V2` | 1810968039 (94803) -> 4249180227 (95046) | shared#10 |
| `ReplicatedStorage.Shared.Config.FXConfig` | 4120294952 (36547) -> 4142395065 (36635) | client_gameplay#25 |
| `ReplicatedStorage.Shared.Core.Loader` | 1189576815 (9830) -> 3067929205 (10844) | client_gameplay#11 |
| `ReplicatedStorage.Shared.Maps.BaseFields` | 1594314183 (18215) -> 272630489 (18961) | shared#14 |
| `ReplicatedStorage.Shared.Maps.MapPaint` | 2999807389 (6679) -> 2714515250 (7149) | shared#15 |
| `ReplicatedStorage.Shared.Maps.MapQuery` | 3137896032 (6531) -> 3452801449 (9721) | shared#13 (+#1) |
| `ReplicatedStorage.Shared.Networking.Net` | 1311658970 (31214) -> 536314714 (32469) | shared#18, #19 |
| `ReplicatedStorage.Shared.Paint.PaintTransport` | 3117996202 (3890) -> 2026041188 (4341) | shared#12 |
| `ReplicatedStorage.Shared.Weapons.ArchetypeRegistry` | 980098315 (3715) -> 3618097880 (4185) | shared#23 |
| `StarterPlayer.StarterPlayerScripts.Client.Bootstrap` | 1474299444 (1938) -> 1823894254 (2431) | client_gameplay#11 |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController` | 1896546650 (59167) -> 321486699 (59776) | client_gameplay#13 (hot) |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.Binder` | 3450880511 (12075) -> 3735266902 (12720) | client_gameplay#19 (hot) |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.InkColors` | 1713600469 (3350) -> 522449029 (3482) | client_gameplay#43 (hot) |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.TeamOutline.Budget` | 2828225826 (1372) -> 53732864 (1456) | client_gameplay#40 (hot, comment) |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.TeamOutline` | 4063388433 (5312) -> 2163498303 (5482) | client_gameplay#40 (hot, comment) |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController` | 3244831532 (89865) -> 2463583659 (90078) | client_gameplay#16, #43 (hot) |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.FXController` | 4259015231 (97080) -> 962378362 (98054) | client_gameplay#20, #60 |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.InputController` | 2764343693 (44359) -> 4111210571 (44547) | client_gameplay#16 |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.KeyBindsController` | 3892378412 (14287) -> 1067045808 (16042) | client_gameplay#37 (+ Flush) |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.LoadingController` | 1404320280 (20534) -> 860025147 (20673) | client_gameplay#55 |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController.JumpMarkers` | 2467937157 (18196) -> 2407894176 (18712) | client_gameplay#20 |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController.MapView` | 4228533857 (72987) -> 2127385703 (73242) | client_gameplay#32 |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController.MinimapView` | 2502146151 (56414) -> 1804740130 (56847) | client_gameplay#31 |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController.TurfRaster` | 4268616066 (23883) -> 973417420 (24069) | client_gameplay#2, #3 (header) |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController` | 2380569689 (71542) -> 1237640052 (72560, High) -> 4090128864 (72686) | shared#1 (High); client_gameplay#67 (r2) |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchTripController` | 2972969455 (47668) -> 4293204068 (50450, High) -> 1844389971 (52838) | client_gameplay#1 (High); #12, #53 (r2) |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.MovementController` | 1874578293 (48289) -> 149067462 (48645) | client_gameplay#35, #36 |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.PaintController.MapAck` | 2476466778 (6465) -> 1329926351 (6700) | client_gameplay#45 |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.PaintController` | 3054332064 (14739) -> 4224271824 (15084) | client_gameplay#28 (part 2) |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.SettingsController` | 1723198352 (5009) -> 1397022980 (6442) | client_gameplay#37 (+ Flush: client_ui_hud#24, #52) |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.SubSpecialController.SpecialVisuals` | 4138220150 (13878) -> 2310300100 (14964) | client_gameplay#20 |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.SubSpecialController` | 483383927 (22234) -> 2686674084 (23189) | client_gameplay#20, #24 |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.WeaponController` | 4123847596 (109505) -> 3502172708 (109625) | client_gameplay#16 (hot) |
| `ServerStorage.Tests.Maps.MapGeometry.spec` | 3921155361 (11084) -> 2476018252 (11260) | shared#15 (existing spec: the pinned old parse) |

Specs (`ServerStorage.Tests.Audit.Gameplay`, Archivable; local copies in `specs/`): `MatchTripReturnGiveUp.spec`
1063047421 (5849 B), `MapQueryCache.spec` 65651907 (7920 B), `LoaderStartErrors.spec` 1405256948 (3573 B),
`MapPaintFaces.spec` 2306663682 (2988 B), `LostEndEvents.spec` 3121144299 (3652 B), `MinimapCardDots.spec` 1748701562
(2631 B; its first draft did not compile: `x :: number < y` parses as a generic type, now parenthesised),
`MatchTripLoadedIn.spec` 4066000821 (2350 B). Audit/Gameplay: 18 passed, 0 failed.

## Modular (2026-11-12/13, MODULAR.md: "Modular, fast, tested"): LIVE 2026-11-13 04:02-04:08Z (overnight protocol)

Records in `modular/`: `pull/` (befores: my live `after/` copies where I edited today, else the 14:41Z recovery copy;
the window's m1 check re-verifies every one live), `hunks/`, `draft/` (afters), `new/`, `specs/`, `push/` (m1..m6, from
`tools/make_modular.py`), `PLAN.tsv`, `rollback_modular.lua` (22 edits, tested offline; run it BEFORE `rollback.lua`, whose
gate refuses while these are live). 23 edits + 2 new modules + 2 specs, all checksum-gated (each batch dry-run in full
first), pushed in one lock hold taken 04:01:52Z (Studio id `92e99a15-ddc5-44f5-a271-aa11087a4091`, restarted 03:29Z):
m1 check 22/22 at their befores; the Shooter diff IDENTICAL on 4 guns x 7 scenarios (every frame's shots, empty clicks
and reticle); m3 new modules; m4 15 Shared edits; m5 7 client edits; m6 specs; plus `Types.Keys` CanPickR15
(audit-server's shared#47 ask: 3014588491 -> 2950668167, additive). `Shared.Utilities.Format` landed as 1644278647
(1723 B: its header now names the spec ModularFormat). `rollback_modular.lua` covers all 23 (tested offline).

| Item | What | Scripts (before -> after) |
|---|---|---|
| shared#25 | Shooter's fire loop -> Common/AutoFire (a once-per-weapon callback keeps every state write in the old order; semi-auto one shot per press); its round spawns -> Common/Rounds.Spawn (one shared extra table per shot: no more garbage than before); AutoFire / Rounds headers updated | Shooter 2022646233 -> 1777488853; AutoFire 39175369 -> 3121936074; Rounds 1392574988 -> 2956497182 |
| shared#29 | ActiveMap from Keys (BaseFields, JumpPads); one reach formula `TurfGrid.Reach` (prepare and BaseFields.splatReach call it); MapConventions reads PaintConfig's thresholds + dead-cell probe | TurfGrid 2234917296 -> 2104634810; BaseFields 272630489 -> 3010845355; JumpPads 2525611102 -> 643799184; MapConventions 3079678231 -> 918045571 |
| shared#46 | AdminProtocol's attribute names from Keys.PlayerAttributes; the Form type's one owner = Characters/RigContract (unchanged: a leaf, only Keys) re-exported by SquidForm, CharacterRig, MovementController (no hot file touched); UpdateLogModel's max from SettingsConfig | AdminProtocol 4230015760 -> 2034151831 (raw hunk); SquidForm 3553022937 -> 1361859713; CharacterRig 2747800564 -> 1959494130; MovementController 149067462 -> 2077505415; UpdateLogModel 1654937146 -> 2541329439 |
| cg#62 (name) | BombVisuals reads Keys.Instances.CombatantsFolder | BombVisuals 2995628465 -> 2507354101 |
| cg#65 (config) | SplatGenerator's three 0.25 = PaintConfig.SmearBehindFactor (the grid's own rule) | SplatGenerator 1593318273 -> 1173344062 |
| map helpers | new MapController.MapUi (`new`, `onScreen`); MapView / MinimapView / MarkerFx alias `new`, MapController + MinimapView use `onScreen` (MapController's local count unchanged) | MapView 2127385703 -> 3247639568; MinimapView 1804740130 -> 1752809827; MarkerFx 2453345882 -> 928516847; MapController 4090128864 -> 358130783; new MapUi 1939029581 (1362 B) |
| Format | new Shared.Utilities.Format: `commas` (3 identical copies) and `clock` (4); QuestDraw + MissionsTrack adopt it (the UI sessions adopt it in their files) | QuestDraw 2213383849 -> 2959293725; MissionsTrack 577975506 -> 1653747632; new Format 1780683435 (1716 B) |
| peers | ConsumableConfig `Rarity = "Rare"` per item (audit-lobby-ui, meta#34); MatchPhases.IsUnderway (audit-server's five copies) | ConsumableConfig 1600074305 -> 3407865081; MatchPhases 487092014 -> 533048212 |
| view-gun | ViewGun + ViewFeel share two identical pieces (clampVector, the breathing figure eight): drafted bit-identical, SKIPPED (the lead's blanket-permission pick, 04:0xZ): two small helpers are not worth another edit in weapon inspect's / first-person polish's files while their rollbacks gate on checksums. **Do after those builds are signed off** (`modular/hot/PROPOSAL.md`) | (MathUtil, ViewFeel, ViewGun not touched) |
| Remotes | no accessor needed: Remotes is frozen data the UI reads directly (`Remotes.<Name>.RateLimit`); a function key would break Net's iteration (audit-lobby-ui agrees) | none |
| shared#47a | LoadingScreen.V2's two dev user ids stay: display content (the dev greeting shows their avatars to everyone), not a privilege list | none |

Spec runs after the push (04:05-04:08Z, one at a time, same hold): Audit/Gameplay 25/0 (the 7 Modular tests included);
Weapons/ 365/0 (10 skipped); Maps/BaseFields 18/0; Maps/MapGeometry 17/0; Paint/ 75/0 (2 skipped); Movement/ 128/0 (1
skipped); SuperJump/Map 85/0; Hud/MinimapRound 17/0; Hud/HudPolish 12/0; Quests/ 88/0 (1 skipped); UpdateList/ 81/0;
Admin/ 470/0 (1 skipped); Inventory/ 390/0; PaintVisual/ 90/0 (1 skipped); Bombs/ 31/0 (1 skipped); Characters/ 259/0
(1 skipped). Told: audit-server (IsUnderway + CanPickR15 live; it switches its four phase copies), audit-lobby-ui
(Rarity, Format, its clock copies, the optional ActiveMap / Combatants literals), audit-hud-ui (Format: HudCallouts'
commas and QueueModel's clock; the EnemyBars literal; CanPickR15 for FinalLayout).

Follow-ups landed by audit-server (04:26Z, its files): its four phase-set copies read MatchPhases.IsUnderway
(MatchmakingService -> 4031160517, MatchPlaceReceiver 315304997 -> 2873451427, LeaveRules 2430131284 -> 1996098212,
RotationMachine 155810052 -> 1153202481), and MovementValidator's Form copy is `RigContract.Form` (2327316905 ->
4141288668), so the Form type has one owner everywhere (Movement/MovementValidator 24/0, Squid/SquidValidation 20/0).

Specs: `Audit/Gameplay/ModularFormat` (3103170682, 2527 B: both formatters against verbatim copies of today's bodies),
`Audit/Gameplay/ModularOwners` (4161823347, 6009 B: thresholds, reach formula vs its old copy, admin names, IsUnderway,
Rarity, MapUi). Shooter: `modular/tools/shooter_diff.lua` runs the live (old) and the draft (new) Shooter side by side
(InkAK / InkBurstRifle / InkShotgun / InkPistol x hold, hitch, ink, release mid-burst, locked, taps, frame rates) and
compares every frame's shots and empty clicks: the Shooter hunk is pushed only on IDENTICAL.

## Overnight decisions (DECISIONS_OVERNIGHT.md, the user's blanket permission 2026-11-13 03:47Z)

**Row 10, BalanceConfig.Apply (shared#5): keep Apply; a missing BalanceConfig warns once in Studio, no live change.**
The eight balance configs (WeaponConfig, SubWeaponConfig, SpecialConfig, PlayerConfig, MeleeConfig, SlideConfig,
PassiveConfig, ItemCatalog) carried the same four-line lookup. It moves into a new `Shared.Core.BalanceHook`
(`apply(configScript, configName, tbl)`, `find(configScript)`) and each config calls it in one line, by an absolute path
(a spec's unparented clone of a config, e.g. Weapons/Melee's rollback test, must keep loading). Found: the same
`Apply.apply(name, tbl)` call as before. Not found: the config keeps its own numbers, as before, and, only when the
config sits in Shared.Config and only in Studio, one warning per config names what is missing (a live game: silent).
Spec `Audit/Gameplay/BalanceHook`. Records in `decisions/` (`pull/` befores: audit-server's D4 afters for the four
configs it changed, the 14:41Z copy for the rest; `hunks/`, `draft/`, `new/`, `specs/`, `push/d10.lua` one-hold batch,
`rollback_d10.lua` (8 edits, tested offline; leaves BalanceHook, removes its spec)).

| Script | before -> after |
|---|---|
| WeaponConfig | 3620812282 -> 3220521057 |
| SubWeaponConfig | 583646947 -> 1459474972 |
| SpecialConfig | 3590808693 -> 615544496 |
| PlayerConfig | 1124539814 -> 2542188683 |
| MeleeConfig | 1350547659 -> 904687654 |
| SlideConfig | 2580649021 -> 4047802232 |
| PassiveConfig | 2206189986 -> 4224283783 |
| ItemCatalog | 3159922223 -> 3298159306 |
| new Shared.Core.BalanceHook | 2541693996 (2254 B) |
| new spec Audit/Gameplay/BalanceHook | 3112065906 (3042 B) |

Status: LIVE 04:13Z (lock hold 04:13:01Z; dry run of all eight first, then the module, the hooks, the spec).
Specs after it (same hold): Audit/Gameplay 27/0 (BalanceHook's 2 included); Weapons/ 365/0 (10 skipped; BalanceConfig's
spec and Melee's unparented-clone rollback test included); Movement/ 128/0 (1 skipped); Specials/ 46/0 (2 skipped);
Inventory/ 390/0; Shop/ 247/0. Lock released ~04:17Z.

## Round 8 (ROUND8.md section E, 2026-11-14)

**E1. UpdateLog's FFA card ("a 3 second shield every time you drop in"): CLOSED as not a bug, no change (row R8-1).**
- The audit (shared#39) compared the card with PlayerConfig.Respawn.SpawnProtection (1.6 s). The card is about FFA
  ("Everyone for themselves on the Testing Map"), and FFA has its own rule: FreeForAllMode `RULES.SpawnProtection = 3`
  ("(2026-11-07) seconds; was PlayerConfig.Respawn.SpawnProtection (1.6)"), used as its RespawnRules.SpawnProtection.
  That is the user's 11-07 pick, live-verified then at 3.01 s, and it ends when you attack.
- 1.6 s is the default the other modes use. Writing 1.6 would make the card wrong.
- Checked live 11-14 02:2xZ (read only, lock free): UpdateLog 2968384435 (unchanged since Round 4), the card text,
  FreeForAllMode's two lines, PlayerConfig's default. The ten cards stay the user's placeholder text.

**E2. "Own particle textures" (local_2c4608bb) owns the ShotVfxConfig lines for shared #41 behind a switch (default OFF).**
- Briefed it (02:1xZ) on:
  - the file: `--!strict`, `Immutable.deepFreeze` at require, so the switch is read at require;
  - the three constants and their uses (SWIRL_FLIPBOOK 125371106485273 x6, SPECS_FLIPBOOK 13332328212 x3, SHARD_DROP
    8271975883 x8); the ids appear in no other script;
  - the 4x4 flipbook layouts, the white art the ink tint needs, and the Fallbacks block and its spec rules;
  - the specs that read the file (they compare CFG values, not ids);
  - why a recompiled detached clone breaks (`script.Parent.Parent.Core.Immutable`), so a pure selector suits the spec;
  - the ambiguous-syntax and pinned-text lessons.
- Its hunk was reviewed and APPROVED (02:4xZ). The change:
  - Hunk 1: the three constants come from PACK_TEXTURES / OWN_IMAGES picked by OWN_TEXTURES.
  - Hunk 2: an `OwnTextures = { Enabled, Pack, Own }` field after Fallbacks.
  - Spec Audit/Gameplay/OwnTextures, 5 tests.
- Checked:
  - its base 4040209759 equals my dump copy byte for byte;
  - the spec's user lists match the config exactly (Swirl x5, Specs x2, Drop x7), and the flipbook claims hold
    (Grid4x4 on the 7 swirl / specs users, none on the drops);
  - ShotVfx preloads only the Fallbacks keys, so the new field is never walked;
  - the return is not type-cast (an extra field is fine under strict);
  - the existing specs compare CFG values;
  - no ambiguous-syntax lines.
- Recommended (not blocking): read the switch from an attribute (`script:GetAttribute("OwnTextures") == true`), so the
  user can flip it without a code push, like my Round 5 switches. The push, its row (R8-2+) and rollback are
  own-textures'.
- LIVE by own-textures, window 02:53-02:59Z: it pushed before my queued approval reached it, as ROUND8 D allows.
  - ShotVfxConfig 4040209759 (49,935 B) -> 4160305808 (51,106 B). OWN_TEXTURES = false, so every emitter keeps today's
    image. Own ids: Swirl 95788227612519, Specs 137879478941844, Drop 105343743930105.
  - Spec OwnTextures 2338088044 (4,084 B).
  - Re-checked offline 02:59Z: its before copy = the reviewed base, the diff = exactly the two approved hunks, the spec
    = the reviewed version.
  - Any later ShotVfxConfig edit of mine rebases on 4160305808. Its rollback (reference/own_textures/rollback.lua)
    restores 4040209759 and removes the spec.
- push2, planned by own-textures (03:0xZ), taking my recommendation:
  - `local OWN_TEXTURES = script:GetAttribute("OwnTextures") == true` plus comments; 4160305808 -> 141511969 (51,268 B).
  - Approved. I suggested creating the attribute as false, so it shows in Properties for the user to tick.
  - Its rollback handles every state (141511969, 4160305808, its ON state 2847674243) back to 4040209759.
  - My rebase point becomes 141511969 once it confirms push2 is live.
  - LIVE 03:12Z: ShotVfxConfig 4160305808 -> 141511969 (51,268 B). Re-checked offline: the diff is exactly the
    attribute read and the two comment updates.
  - Its specs passed with the attribute unset and then true (14 runs, 0 failed). The in-play captures read the same,
    so its row R8-10 recommends ON.
  - **My rebase point for ShotVfxConfig is now 141511969.**
  - 03:59Z: own-textures created the attribute OwnTextures = false on the module (Source unchanged, still off), so
    Properties shows a tick box; ticking it turns the game's own textures on from the next client start. Its
    switch_off.lua now sets false, switch_on.lua sets true, and rollback.lua clears it.
- push3, the lead's follow-up: the splat flipbook and the glowspark join the same switch. 141511969 -> 2406282696
  (51,724 B). Reviewed and APPROVED (04:1xZ, before its push).
  - The diff is exactly as described. Both constants are defined (lines 120 / 124) before their first use (159 / 266).
  - The users match its spec v2: Splat = SplatFlat, SplatFace, BurstSplat, MuzzleSplat and MuzzleFlash (all Grid4x4);
    Spark = SparksLinger (no flipbook).
  - The Fallbacks keys follow the switch, and the two stills differ from every id. So with the switch on, ShotVfx
    preloads the own splat and spark, and a failed load still falls back to the stills.
  - My rebase point becomes 2406282696 once it confirms push3 is live.
- push3 LIVE 04:2xZ (2406282696, the approved version). push4 LIVE right after: 2406282696 -> 3802055315 (51,724 B), one
  line, OWN_IMAGES.Splat 95095001933723 -> 96352458267527 (a redrawn splat that reads like the old one in play).
  - Re-checked offline: exactly that line; every id is distinct, and none equals a Fallbacks still.
  - Attribute OwnTextures = false. OwnTextures.spec v2 3550099016 (6 tests); its runs passed off and on.
  - **My rebase point for ShotVfxConfig is now 3802055315.** Its rollback.lua takes every state back to 4040209759.

**Dead code scan (round 8 B, 03:1xZ):** it removed nothing, and none of my checksums moved. It lists three of my modules
that the running game never loads (each has a spec or a DevTools reader), with the decision left to the user
(dead_code/REPORT.md list A). My view, sent to it: keep all three.
- Weapons.Archetypes.Dualies: the user's weapon ideas plan revives it ("Dualies -> Ink Akimbo"), and it is loaded by
  name only.
- Maps.MapInfo: used by the Studio map tools (MapKit, MapValidator).
- Utilities.Assert: a tested helper listed in CONTRACTS.md; keeping it is a preference. Removing it means removing its
  spec too.

## Round 6 (ROUND6.md, 2026-11-14): LIVE in WIP (push window 01:34:35-01:38:35Z; not published)

**Result.**
- 6 scripts changed (batch A), 3 new specs. Batch B (the 4 IgnoreGuiInset swaps) was NOT pushed: the window's
  preflight found that setting IgnoreGuiInset = true does not set ScreenInsets to None (ScreenInsets None does read back
  IgnoreGuiInset true, and the false / CoreUISafeInsets pair maps both ways), so ScreenInsets None is not proven to be
  the same layout. It stays, with its drafts in `round6/edits_skipped/` and `round6/skipped_B/`.
- Specs, 11 runs, 1,457 passed, 0 failed, 11 skipped: Audit/Gameplay 76/0 (with the 3 new specs), Maps/BaseFields
  18/0, Hud/MinimapRound 17/0, Hud/HudPolish 12/0, SuperJump/Map 84/0, Hud/InspectPill 13/0, MatchEnd 287/0,
  Loading/LoadingArrival 29/0, Menus/RankedPanel 3/0, Weapons 628/0 (11 skipped), InputCamera 290/0.
- The window took the lock after audit-hud-ui's "item 0 playtest 2" hold, which my waiter read as its leave fix; the
  fix had not gone yet, so the window was kept to 4 minutes and audit-hud-ui was told at once.
- MinimapView's live base (1752809827) differed from my old Modular copy (1804740130): someone edited it after my
  Modular round. It was pulled live and gated on, so nothing was overwritten.

**Read-only window 01:11:20-01:12:15Z (Studio f5befaa2):**
- Pulled the 10 scripts of #63 / #69 live (`round6/pull/`, bytes and checksums checked; WorldQuery's live checksum
  equalled the 11-13 dump copy). The bases are in `round6/base/` with `BASES.tsv`.
- Ran the require-cycle survey (`round6/RequireGraph.lua`).
- A slip: at ~01:16Z one sub-second read-only call (detached instances only) was sent while audit-server held the lock
  for a playtest. Studio was in Play mode, so it did not run. Since then every Studio call checks the lock first.

**client_gameplay#63, polls -> signals where the behaviour is identical:**
- WeaponController's 1 Hz refresh of the muzzle line-of-sight exclusions becomes `WorldQuery.Watch` (new, shared,
  additive). It refreshes when a player's Character is set or cleared, a player joins, or Workspace.BotCharacters
  comes or goes. Those are exactly the inputs of `Refresh` (each player's Character, the bot folder as a whole), so it
  is the same list, never up to 1 s stale. A leaving player's destroyed model may stay listed until the next change; it
  cannot be hit. Spec: Audit/Gameplay/QueryWatch.
- Stay, with reasons:
  - BaseFieldController's 0.5 s Apply. Its source, `BaseFields.Active()`, is itself a timed rescan
    (BaseFieldConfig.RescanInterval) with no change signal. Apply also covers late-replicated panels, a new map, a moved
    or resized panel, a removed panel and a collider other code destroyed. Its cost is a few comparisons twice a
    second; making it event-driven means reworking BaseFields, not swapping a poll.
  - PaintController's layout retry. It is a backoff retry for a snapshot whose layout did not match (the map still
    streaming in), not a poll of a value. A part-arrival trigger would change when retries run, and would stop retrying
    a mismatch that streaming did not cause.
  - CharacterController's per-frame rig wait. It is bounded: it runs only between a spawn and the server's rig landing,
    a few frames. Its condition spans five things that replicate in any order (the root, its collider size, the form
    colliders, Humanoid.EvaluateStateMachine, the CombatantId attribute). An event version risks one missed signal
    leaving the character never bound.

**client_gameplay#69, superseded APIs -> identical replacements:**
- `x.Font = Enum.Font.X` -> `x.FontFace = Font.fromEnum(Enum.Font.X)`: RankedPanel 5 (Gotham, GothamBold, GothamBlack),
  movement DebugOverlay 1 (Code). Setting Font sets exactly that FontFace; the codebase already writes FredokaOne this
  way.
- `RunService.RenderStepped` -> `RunService.PreRender`, where order does not matter: MatchTripController's step and
  MinimapView's round step. Measured frame order (memory "particle slots"): BindToRenderStep, then RenderStepped, then
  PreRender, then the draw. Both callbacks still run after every BindToRenderStep, so MinimapView's "MapController's
  render step runs before" still holds. They only move their own timers and UI, which nothing else reads later in the
  same frame.
- `IgnoreGuiInset` (DebugOverlay, MatchTripController, FpsCounter, MapView) STAYS. The preflight showed that
  IgnoreGuiInset = true does not set ScreenInsets to None, so the drafted swap is not proven to be the same layout.
- Spec: Audit/Gameplay/ModernApis (FontFace from an enum font is that font; the four changed files no longer use the old
  fonts or RenderStepped).
- Stay: MapView's `LONG_NAME_FONT = Enum.Font.FredokaOne` feeds `TextService:GetTextSize`. Its FontFace replacement,
  GetTextBoundsAsync, yields inside the layout pass (the same reason as Round 5's LoadingScreen.V2 measures).

**client_gameplay#39, start-up require cycles:**
- Spec Audit/Gameplay/RequireCycles builds the require graph of the client's start-up modules (Client, Shared,
  ReplicatedFirst: 667 modules, 2239 requires, 2201 resolved on 11-14) from Source.
- Each run names every cycle in one warning. It fails on a new cycle, or on a cycle with no lazy require (a top-level
  loop would fail the boot).
- A running client cannot read Source, so "at start-up" is the suite's run, not the game's boot. The Loader already
  refuses a cycle in declared Dependencies, and Roblox already fails a top-level require loop; only lazy cycles can
  hide.
- The cycles (11-14), each closed by a require inside a function:
  - CharacterVisualController <-> WeaponController (CVC -> WeaponController lazy; WeaponController -> CVC at the top)
  - EquipController <-> UIController (EquipController -> UIController lazy; UIController -> EquipController at the top)
  - MatchmakingController <-> PartyController (both lazy)
- The rest of #39 (work at require time, the callbacks to pass in) stays: refactors when each file is next touched, as
  ROUND5 item 5 listed.

**Push (`round6/build6.py`; every dry run first, then all writes). Batch A LIVE 01:3xZ, 6/6 OK:**
- WorldQuery 4066067520 -> 2558241627 (5805 B)
- WeaponController 3502172708 -> 2950586312 (109689 B)
- RankedPanel 2960819778 -> 2433244479 (13458 B)
- DebugOverlay 2607639700 -> 1340840357 (2188 B)
- MatchTripController 1844389971 -> 658434856 (53021 B)
- MinimapView 1752809827 -> 2644065220 (56710 B)
- Specs created at their exact checksums (`push/r6_specs.lua`): QueryWatch 2472 B 3208178671, ModernApis 2338 B
  1073338999, RequireCycles 9899 B 775590772.
- Rollbacks (rebuilt for batch A only; proven offline): `rollback_round6.lua` (6635 B, 665291322) and
  `rollback_round6_A.lua` (6686 B, 3291329276). REMOVE_SPECS = true also removes the 3 specs.
- `after/` holds the six copies and the three specs; the replaced copies are in `round6/after_pre_r6/`.

## Round 5 (ROUND5.md, 2026-11-13 evening): LIVE in WIP (windows 00:01:45-00:13:58Z, 00:19:16-00:20:02Z and 00:22:57-00:24:08Z on 11-14; not published)

**Window (lock 00:01:45-00:13:58Z, Studio 46e3ce5c-..., after audit-server's #37 move (23:34Z) and its own Round 5
(23:55Z); none of its 117 edited scripts is one of my 28).**
- Base check: 28 of 28 bases live; AgEdit 3261636683 and AgSpecRun 2960637651 in place.
- Batch A was refused once by its own dry runs, so nothing was written. Signal's new line
  `(node :: ConnectionState)._waiter = thread` after `end)` is "Ambiguous syntax" in Luau. A scan found one more such
  line, in batch C (ShotVfx: `(carrier :: Carrier).At = ...` after `... = self._frame`). Both became a typed local
  (`waitNode` / `carriedNow`, no clash in either file); same behaviour.
- After that fix: `build.py` re-run (only Signal 1509891768 -> 4149723434 and ShotVfx 2063327836 -> 2886013098 moved),
  the four rollbacks re-proven offline (28 / 15 / 3 / 10 entries back to base byte for byte), and the batch diffs were
  exactly those two hunks.
- Then batch A 15/15 OK, batch B 3/3 OK, batch C 10/10 OK (each dry-runs all, then writes all), and the 5 specs created
  at their exact sizes and checksums. A final read: 33 of 33 live (28 scripts + 5 specs); the five new switches unset
  (off = today); CameraController RawFrameVelocity / NoPadAssistOnMouse true.
- Specs, 13 runs, 1,618 passed, 0 failed, 9 skipped:
  - Audit/Gameplay 69/0, Paint 186/0 (3 skipped), Foundation/Signal 34/0, Loading 136/0, AudioFX 198/0 (1 skipped).
  - Characters 259/0 (2 skipped), Weapons/Recoil 15/0, Admin/DashboardConfig 7/0, Quests 94/0 (1 skipped).
  - Titles/EquipTitleRemote 11/0, UIKit/Contracts 12/0, Menus 307/0 (2 skipped), InputCamera 290/0.
- `after/` now holds the 28 Round 5 copies and the 5 specs (79 files; the 6 it replaced are in `round5/after_pre_r5/`;
  22 bases were new to `before/`).
- audit-server was told at once, so it can push its half of server_match#45 (SpecialService, RemoteFuzz.spec) in its
  R5-17 window.
- A sixth spec, second window (lock 00:19:16-00:20:02Z, after audit-server's window F): the R5-6 switch had no spec of
  its own (its core, `Progress.status`, is pinned by Loading/LoadingProgress). `Audit/Gameplay/StatusFromStage`
  (3711 B, 2131799964) runs V2 compiled from Source on detached copies, switch off and on. Off: the fill's text, and no
  note when the save times out. On: "Fetching your save..." at 0.5 s, then "Your save is taking a while..." when the
  save times out at 20.5 s. The place's own value is never touched. Results: StatusFromStage 2/0, Audit/Gameplay 71/0,
  Loading/LoadingV2 20/0; V2 still 621540536 with the switch unset. `build.py`'s R5_SPECS (the rollback's REMOVE_SPECS
  list) now has 6 names; the rollbacks were re-proven offline; the creator is `push/r5_spec_status.lua`.
- Switches on, third window (lock 00:22:57-00:24:08Z; the lead's ask under the user's "take the recommended option";
  the lead's final pass followed):
  - ProjectileRenderer.FireFollowsTier (R5-3), AudioController.VoicePriority (R5-5) and LoadingScreen.V2.StatusFromStage
    (R5-6) set to true. The setter refused unless each module was at its Round 5 after and the switch was unset.
  - Sources unchanged: 91477068 / 475232051 / 621540536.
  - SharedAuto (R5-2) and CountSeconds (R5-4) stay unset until the phone / 30 fps look.
  - With the switches on: FireFollowsTier 3/0, VoicePriority 5/0 (its CanRestartLoop case returns early while the switch
    is on), StatusFromStage 2/0, AudioFX 198/0 (1 skipped), Loading 138/0 (the filter also matches the StatusFromStage
    spec's tests).
  - VoicePriority is read at load, so a client started after the flip uses it.
  - An offline pre-check found no existing spec that depends on the fireball / rocket counts, the join screen's status
    line or the 2D voice order. LoadingArrival's status checks are Variant screens, which return before the switch line.
  - `build.py` now writes the unsets: the combined rollback unsets all five switches turned on in Round 5 (the two camera
    switches too); part B unsets StatusFromStage; part C unsets FireFollowsTier and VoicePriority.
  - Re-proven offline. Rollbacks: rollback_round5.lua 52092 B 3338264999; _A 18433 B 3200061664; _B 4311 B 1496119815;
    _C 29442 B 208486769.

**Fix after the lead's full suite (00:29-00:32Z: 9238 passed, 5 failed; 4 from my batches). LIVE in WIP: window
00:49:14-00:50:35Z, after the lead's "lock free".**
- Studio had restarted for the lead's final pass (now f5befaa2-27c0-4fe1-844c-a13b7132aa41), so AgEdit and AgSpecRun
  were reinstalled with exact bytes (3386 B 3261636683, 1770 B 2960637651).
- The 4 scripts were at their 00:13Z afters; `push/r5_fix_push.lua` landed 4/4 OK.
- Specs: Damage/NoClientDamage 3/0, Match/RespawnNow 14/0, Movement/Slide 15/0, SettingsSystems/ParticleCap 7/0,
  Audit/Gameplay 71/0, Foundation/Net 34/0, AudioFX 198/0 (1 skipped): 342 passed, 0 failed.
- The switches survived the restart: FireFollowsTier, VoicePriority, StatusFromStage and the two camera switches are
  true; SharedAuto and both CountSeconds are unset.
- `after/` now holds the four fixed copies (Remotes = its base). audit-server was told "lock free".
- Damage/NoClientDamage, Match/RespawnNow and Movement/Slide expected `Payload` "ClientReady" (they got "Empty"). Not
  a wire change: Net never reads `Payload` (it checks Direction, Reliability and RateLimit; validators are keyed by
  message name). But the specs pin a real contract. The validators of these requests accept exactly the ClientReady
  shape `{ ClientVersion: string? }`: RespawnNowRules, Slide, SocialSchemas.LeaveQueue (RequestLeaveQueue's and
  MatchLoadedIn's; its comment says "Types/Net.ClientReady"), and PaintTransport. So shared#20's premise ("the wrong
  shape") was wrong, and `Empty = {}` was the less accurate name.
  - Fix: renamed back. Remotes' six Payloads are "ClientReady" again (Remotes back to its base 1139142280), Types.Net's
    `Empty` becomes a three-line note under ClientReady, and the PaintTransport comment is as it was.
  - shared#20 is CLOSED as not a bug. No spec was edited.
- SettingsSystems/ParticleCap (wiring) pins `effects:SetTier(graphicsTier())` in ProjectileRenderer. cg#21 had split it
  into `vfxTierName = graphicsTier()` + `effects:SetTier(vfxTierName)`: the same tier reached the effects, but the pin
  was gone.
  - Fix: graphicsTier itself keeps the tier (`vfxTierName = tier`, or "Medium" on a failed lookup). Both its callers hand
    the result to the shot VFX, so it is the same value at the same moment.
  - `Tier = graphicsTier()` and `effects:SetTier(graphicsTier())` are back as they were. No spec was edited.
- Drafts: `edits/a_shared20.py` and `edits/j_cg21.py` were rewritten (the old ones are in `round5/pre_fix/edits/`);
  `build.py` re-run (27 scripts now). `fix.py` writes `push/r5_fix_push.lua` (one all-or-none batch, 4094 B, 983987582)
  and `rollback_fix.lua` (back to the 00:13Z afters, 3970 B, 1285923738), each proven offline byte for byte:
  - Types.Net 1199647400 -> 3480977071 (33335 B)
  - Remotes 1150785640 -> 1139142280 (17365 B, its base)
  - PaintTransport 4080077845 -> 286637992 (4726 B)
  - ProjectileRenderer 91477068 -> 3859912645 (62066 B)
- Rollbacks:
  - `rollback_round5.lua` and its A/B/C parts are rebuilt from the fixed afters (27 / 14 / 3 / 10 entries, re-proven;
    the switch unsets kept): rollback_round5.lua 51080 B 917984384, _A 17328 B 3447365524, _B 4311 B 1496119815,
    _C 29535 B 1928720091.
  - The 00:13Z ones in `round5/pre_fix/` applied until the fix push landed (00:50Z); now the rebuilt ones apply.

Done already (window 22:54-22:59Z, with the Remove Ranked gate): the lead's 22:5xZ item, R5-8: CameraController
`RawFrameVelocity` and `NoPadAssistOnMouse` set to true (were unset), then Audit/Gameplay/CameraHitchVelocity 2/0,
Audit/Gameplay/PadAssistMouse 2/0 and InputCamera 290/0 with them on. `rollback_round5.lua` puts them back to unset.
The base check in that window: 22 of 23 bases live; TurfGrid was at my Modular after (2104634810, pulled to
`round5/pull/`), so its draft was rebased on it (after 2408144232); the rollbacks were re-proven offline.

Records: `round5/` (`base/` the bases with `BASES.tsv`; `edits/*.py` one file per finding, hunks with `<T>` for a tab;
`build.py` applies them the way AgEdit does and writes `after/` + `after/SUMS.tsv`, `push/r5_push.lua` (and the three
batches `r5_push_A` shared / `_B` loading / `_C` client, each dry-run-all then write-all), `rollback_round5.lua`
(run it FIRST, before `round4/rollback_round4.lua`); `make_specs.py` -> `push/r5_specs.lua`; `specs/` the 5 specs;
`edits_peer/i_sm45_server.py` audit-server's half of server_match#45, only with its OK).

Same behaviour, cleaner code:
- shared#20: CLOSED as not a bug (11-14, see the fix above): the six empty requests keep ClientReady, the shape their
  validators accept; Types.Net carries a note. The 00:01Z version: a Types.Net `Empty` payload type; the six empty
  requests in Remotes named it (they named ClientReady). Docs / types only. MatchmakingService:1553 (MatchLoadedIn checked with the LeaveQueue schema) is audit-server's file:
  told them (naming only); audit-server leaves it (not worth a window) and records it as left.
- shared#21: RequestSchemas' title-id limit (and TitleConfig's require), PaintTransport's Remotes check and KeyBinds'
  key table move from require time to the first call. KeyBinds line 734 (`published = current()`) stays: it records
  the keys in force at load, the baseline Changed compares against (one table pick, no loop).
- shared#27: DecodeSnapshotOwners checks its arguments (it promises never to throw); ApplySnapshot puts the previous
  owners back when the loaded hash does not match (a buffer copy per snapshot; a reload only on a mismatch);
  FaceToCell clamps NaN; ApplyRecord refuses a non-finite position like its other bad fields.
- shared#35: Signal: a Wait pending at Destroy returns (no values); a dead runner thread is replaced. No game code
  waits on a project Signal. The "no timeout" part stays a note (callers use task.delay).
- shared#42: MapPictures, BalanceConfig, AdminDashboardConfig, QuestCatalog (its templates too), RecoilConfig and
  ViewFeelConfig deep-frozen. Writers checked on both sides (every script and spec in the 07:08Z dump, local and loop
  aliases, insert / remove / sort / clear / setmetatable): none. The Balance Editor's export writes a plain `return {`:
  pasting a new export drops the freeze again (harmless).
- shared#45: Roblox's join screen is removed only once ours has a parent (LoadingBoot); the V1 rollback look follows
  the match stages, reports its variant and takes the teleport copy down on a match server; V2's status line from the
  real stage is a switch (R5-6). V2's two GetTextSize measures stay (the replacement yields inside the layout pass).
- client_gameplay#48: ProjectileRenderer logs a failed graphics-tier lookup once (still Medium).
- server_match#45, the types half: SpecialUseRequest / SpecialActionRequest lose TargetPosition (never sent or read).
  The validators (SpecialService) and RemoteFuzz's two cases are audit-server's: it confirmed nothing reads the field
  and pushed them itself with my exact hunks (`edits_peer/i_sm45_server.py`), LIVE in its window F 00:14-00:17Z:
  SpecialService 103664036 -> 641484895, RemoteFuzz.spec 3152063161 -> 3750607423; Specials/ 46/0 (RemoteFuzz skips in
  Edit mode: the lead's playtest suite is its first run). Its rollback `undo_R7B` (audit-server/rollback/undo/) does
  not depend on my Types.Net half.

Behind switches, built default OFF = today (decision rows R5-2..R5-6, each with a spec); R5-3, R5-5 and R5-6 were
turned ON at 00:23Z (the recommended option; see the third window above), R5-2 and R5-4 stay off:
- cg#8 `FXController.Quality.SharedAuto`; cg#21 `ProjectileRenderer.FireFollowsTier`; cg#46 `CountSeconds` on
  CharacterVisualController.Puppet and ProjectileRenderer.ShotVfx; cg#57 + #58 `AudioController.VoicePriority` (read at
  load); shared#45 `LoadingScreen.V2.StatusFromStage`.
- Closed by decision row: shared#4 (R5-7: accept the risk now; a server aim-statistics signal later).
- Stay (ROUND5.md item 5, no change): cg#10, #26, #42, shared#11, #28 (need a phone); #34, #56 (the Input Action System
  move); #39, #63, #69 (refactors when each file is next touched); shared#41, #44 (the user's assets / pick).

New specs (Tests.Audit.Gameplay): R5Shared (shared #21 #27 #35 #42), SharedAutoQuality (cg#8), FireFollowsTier (cg#21),
CountSeconds (cg#46), VoicePriority (cg#57 #58), StatusFromStage (shared#45, added in the second window). The switch
specs follow whichever value the switch has in the place, or test both values on compiled copies.

The 28 scripts pushed at 00:13Z (base -> after; every after was the live checksum then). Since the 00:50Z fix, 27 stay
changed: the four fixed rows show the 00:13Z after, then the live one (`round5/after/SUMS.tsv` has the current set):

| Script | Base | After |
|---|---|---|
| `ReplicatedStorage.Shared.Types.Net` | 1966845973 (32948 B) | 1199647400 (33280 B); fixed 3480977071 (33335 B) |
| `ReplicatedStorage.Shared.Networking.Remotes` | 1139142280 (17365 B) | 1150785640 (17329 B); fixed = its base 1139142280 (17365 B) |
| `ReplicatedStorage.Shared.Paint.PaintTransport` | 2026041188 (4341 B) | 4080077845 (4791 B); fixed 286637992 (4726 B) |
| `ReplicatedStorage.Shared.Networking.RequestSchemas` | 692512536 (12300 B) | 2034445109 (12642 B) |
| `ReplicatedStorage.Shared.Input.KeyBinds` | 1388307240 (29815 B) | 48962823 (30164 B) |
| `ReplicatedStorage.Shared.Paint.PaintCodec` | 463326367 (17865 B) | 2989043331 (18687 B) |
| `ReplicatedStorage.Shared.Paint.SurfaceMapping` | 562839580 (28592 B) | 825082406 (28716 B) |
| `ReplicatedStorage.Shared.Paint.TurfGrid` | 2104634810 (33268 B) | 2408144232 (33637 B) |
| `ReplicatedStorage.Shared.Utilities.Signal` | 2914466380 (8122 B) | 4149723434 (9092 B) |
| `ReplicatedStorage.Shared.Config.MapPictures` | 3468140225 (2023 B) | 3246942325 (2163 B) |
| `ReplicatedStorage.Shared.Config.BalanceConfig` | 986807132 (11770 B) | 1070565920 (11910 B) |
| `ReplicatedStorage.Shared.Config.AdminDashboardConfig` | 3846204843 (16279 B) | 3797441907 (16419 B) |
| `ReplicatedStorage.Shared.Config.QuestCatalog` | 335427660 (9007 B) | 863427565 (9192 B) |
| `ReplicatedStorage.Shared.Config.RecoilConfig` | 3225513171 (6001 B) | 423877031 (6127 B) |
| `ReplicatedStorage.Shared.Config.ViewFeelConfig` | 3048197035 (7369 B) | 4033952551 (7495 B) |
| `ReplicatedFirst.LoadingBoot` | 4085122341 (3993 B) | 3992984456 (4268 B) |
| `ReplicatedFirst.LoadingScreen` | 300674042 (65111 B) | 2264408789 (65764 B) |
| `ReplicatedFirst.LoadingScreen.V2` | 4249180227 (95046 B) | 621540536 (95383 B) |
| `StarterPlayer.StarterPlayerScripts.Client.Rendering.ProjectileRenderer` | 3171391351 (58526 B) | 91477068 (62025 B); fixed 3859912645 (62066 B) |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.FXController.Quality` | 3425388286 (4399 B) | 536542833 (6296 B) |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.FXController` | 962378362 (98054 B) | 3342032859 (99782 B) |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController` | 2463583659 (90078 B) | 57079565 (90334 B) |
| `StarterPlayer.StarterPlayerScripts.Client.Rendering.PaintRenderer` | 2073785953 (18778 B) | 2118676722 (19486 B) |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.DiagnosticsController` | 3531249665 (7791 B) | 1501765384 (8051 B) |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.Puppet` | 2202074831 (60772 B) | 1158737383 (61544 B) |
| `StarterPlayer.StarterPlayerScripts.Client.Rendering.ProjectileRenderer.ShotVfx` | 3536379352 (87956 B) | 2886013098 (88910 B) |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.AudioController.VoiceAllocator` | 3894869530 (5705 B) | 241777455 (7356 B) |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.AudioController` | 100514297 (48778 B) | 475232051 (50292 B) |

## Round 4 (ROUND4.md, 2026-11-13 12:3x-13:4xZ; Studio a07c2427-... then e52500d5-... after an MCP reconnect at ~13:07Z, no restart)

Records: `round4/` (`push/` every push script, `specs/` local spec copies, `playtest/` the playtest scripts + raw numbers
in `results_1305Z.md`, `bench/` the Edit checks, `rollback_round4.lua`). Windows:
- window 1, both locks, 13:05:32-13:13:06Z: the SplatPayout schema, then the measurement playtest;
- window 2, build lock, 13:18:27-13:23:08Z: the decision builds, Recoil, the view-gun dedupe, the Edit checks;
- window 3, build lock, 13:41:28-13:43:55Z: the cg#50 and cg#51 switches.
A slip: at ~13:14Z one read-only execute_luau scanned every script's Source in four services (looking for UpdateLog
readers) while testingmap held the build lock; it blocked Studio for some seconds and the MCP connection closed. Nothing
was written; I kept to small targeted reads after that.

### Item 2, client_ui_hud #13: the SplatPayout follow-up event (agreed with audit-server; consumer audit-hud-ui)
CombatantEliminated stays frozen. A new reliable server-to-client event, owned by MatchService, which MatchMachine fires
right after it counts a splat: one per earner (the killer, then each assister); nothing for a splat that pays nothing or
a round that RewardPolicy skips. Payload `{ VictimId, ServerTime (the CombatantEliminated's own), Role "Killer" |
"Assist", Lines { Kind, Label, Amount } (KillRewards' Line shape, the server's streak), Total, KillerStreak?,
FirstSplat?, MatchId? }`; KillerStreak / FirstSplat only for "Killer".
- `Shared.Types.Net` 2479315261 (32067 B) -> 1966845973 (32948 B): `SplatPayoutLine`, `SplatPayout`.
- `Shared.Networking.Remotes` 1463727777 (17087 B) -> 1139142280 (17365 B): `SplatPayout = s2c("SplatPayout",
  "MatchService", ...)`, after RotationStateChanged.
- New spec `Audit/Gameplay/SplatPayoutSchema` 2712577376 (1863 B): 3/0.
- Runs: Core/Contracts 10/0, Foundation/Net 34/0, Social/Structure 9/0, Damage/NoClientDamage 3/0, UIKit/Contracts 12/0,
  Hud/Emote 25/0, Audit/Lobby/ModularReads 11/0 (Foundation/Integration/Net and QA/Integration/RemoteFuzz skip in Edit).
- audit-server and audit-hud-ui have the checksums (13:13Z); audit-server's firing lands in its own window.

### Item 3, cg#66: closed, not a bug (verified both sides with audit-server)
Server (audit-server confirmed on its live copies): MapManager.LoadMap unloads the current map before it clones and
parents the new ActiveMap (+ _removeStrays), so a client never holds two; PaintService answers every snapshot request
and broadcasts Reset + Snapshot on each new session; only Net's own rate limit (2 burst, 0.2/s) can drop one. Client:
every PaintSplatBatch without a baseline re-asks (throttled 5 s, inside that limit), a layout change re-asks, and a
snapshot whose layout doesn't match yet stays pending with a backoff retry. "Requested once, no retry" does not hold.

### Item 1, the PC half of the 17 "needs a device / MicroProfiler / a check" skips (one measurement playtest + Edit checks)
Numbers: `round4/playtest/results_1305Z.md` (lobby with an 11-combatant CTF bot round on TidewaterPlaza, 40 s; a
1,000-coin quest burst, 6 s; a bot duel, 38 s; Studio at 56 fps). Rule: fix what shows a real cost or bug on PC.
Nothing qualified for a code change; the phone half stays owed with these PC numbers.

| Finding | Measured on PC | Number | Outcome |
|---|---|---|---|
| cg#9 FXController per-frame lookups | FXController label | 0.178 ms/frame (11 combatants), 0.084 (duel) | no PC cost; phone owed |
| cg#10 coins not pooled | 1,000-coin QuestBurst | FX 1.08 ms/frame for 6 s (from 0.18), one 32.8 ms frame at the start, +447 instances | real but rare (a quest burst; 3 weekly quests): pooling owed with the phone numbers |
| cg#22 NumberSequence per frame (ShotVfx) | ProjectileRenderer label | 0.157 ms/frame in the bot fight | no PC cost; phone owed |
| cg#23 projectile raycasts | ProjectileRenderer label | 0.157 (lobby fight) / 0.082 (duel) ms/frame | no PC cost; "measure first" on a phone owed |
| cg#26 Flush writes every dirty page in one frame | PaintRenderer measure | max 15.66 ms (at join, every page dirty), 0.08 ms/frame average; duel max 4.09 | a join-time spike; the one-image-per-frame question needs the phone |
| cg#27 paint pages kept after the map goes | PaintRenderer stats | 4 pages: 12.1 MB images + 15.3 MB CPU (High) | 27 MB until the next snapshot: nothing on PC; phone owed |
| cg#29 SplatGenerator sort + allocations | Profile | all phases 0.54 ms/frame with 10 bots painting; Sort 9.4 us per stamp (0.025 ms/frame); 83 of 2246 renderer steps over budget, max 29.7 ms | the sort is negligible on PC; rare over-budget spikes; phone owed |
| cg#30 TurfRaster full refresh | map raster stats | lobby: 0 refreshes (nothing refreshes while undeployed); duel 96 x 128: 23 refreshes in 38 s | no PC cost; a big-map phone check owed |
| cg#33 MapController step | MapController label | 0.069 (lobby) / 0.082 (duel) ms/frame | no PC cost; phone owed |
| cg#49 touch step on PC | MobileController label | 0.013 ms/frame | closed: negligible on PC (phones need the step) |
| cg#54 two UIScales on a widget | engine check (Edit) | only the FIRST UIScale applies (0.5 then 0.8 -> 50 px); UiScaler's own header relies on exactly that (ours goes first, carrying the others' Scale) | PC: as designed; the 0.8 / 1.2 layout check on a phone owed |
| cg#59 AudioController per play + preload | AudioController label | 0.011-0.024 ms/frame | closed on PC; the preload order on slow phones owed |
| cg#61 ProjectileRenderer pools / Alive | label + code | 0.157 ms/frame; nothing calls Cancel | no PC cost; phone owed |
| shared#11 sin / cos determinism | — | one machine cannot differ | the phone vs server check owed |
| shared#22 grates (5 pass-throughs) | map scan (Edit) | 0 grates and 0 rails on all 6 maps | closed: unreachable on today's maps (re-check when a map gets grates) |
| shared#28 small tables on hot paths | game VM heap | LuaHeap 74 -> 91 MB over 40 s, max 106 (>= 0.8 MB/s for all systems) | not isolable on PC; a phone profile owed |
| shared#31 RailProbe scans every rail | map scan (Edit) | 0 rails: it returns at once | closed (same re-check note) |

Also seen (not on my list, for the lead): a new round's paint snapshot took one 131 ms frame (Recv.PaintSnapshot, the
duel's second round, Intro) and its Reset 12 ms.

### The unblocked hot-file items (lead 12:5xZ) and the view-gun dedupe
| Finding | Outcome |
|---|---|
| cg#14 third-person probe in first person | CameraController 0.148 ms per frame in the duel: no PC cost; phone owed; no switch built |
| cg#15 AimTargets rebuilt per frame | inside CameraController's 0.15 ms; grows with combatants: phone owed |
| cg#17 first-person allocations | CharacterVisualController 0.109-0.163 ms/frame: phone owed |
| cg#18 WeaponController per-frame rebuild | 0.05-0.08 ms/frame: phone owed |
| cg#41 puppet wall-swim raycast before culling | inside CharacterVisualController's 0.1-0.26 ms/frame: phone owed |
| cg#42 gun re-cloned per weapon switch | an event, not measured: "measure first" owed |
| cg#45 AvatarKid weak-keyed `forgotten` | closed, not a bug: the weak key stays alive as long as any code holds the template (the only way to look it up); the audit's strong table would leak every removed avatar template |
| cg#46 frames counted, not seconds | listed for the user (low-fps look): recommend counting seconds behind a switch, checked at 30 fps |
| cg#50 hitch velocity | BUILT behind the CameraController attribute `RawFrameVelocity` (unset = off = today's): an anchored subject's velocity divides by the raw frame time instead of the clamped step, so a hitch no longer reads up to 5x too fast (a pure `CameraController._kinematicVelocity`, used by subjectVelocity; stepFollow gets the raw frame time). Recommend ON. Spec Audit/Gameplay/CameraHitchVelocity 1547225570 (1778 B) 2/0 |
| cg#51 pad assist on mouse frames | BUILT behind the CameraController attribute `NoPadAssistOnMouse` (unset = off = today's): InputProcessor's ConsumeLookDelta also returns whether mouse movement fed the look (any size, even below the 2 px device switch); CameraController keeps it in `assist.MouseLook`, and with the switch on such a frame gets strength 0, except the admin Auto Aim power (its assist on mouse is by design). Recommend ON. InputProcessor 1941637800 (41938 B) -> 3962586540 (42480 B); InputController 4111210571 (44547 B) -> 3652072895 (44619 B; the signature only); spec Audit/Gameplay/PadAssistMouse 3640569263 (1920 B) 2/0 |
| shared#24 Recoil: a closure per shot | BUILT: `pcall(CONFIG_SCRIPT.GetAttribute, CONFIG_SCRIPT, name)`, the same read and nil on failure. Recoil 425915441 (6152 B) -> 3690977560 (6257 B); Weapons/Recoil 15/0 |
| view-gun dedupe (MODULAR.md) | BUILT, the 11-12 bit-identical draft on the same befores: MathUtil 1205170446 (7575 B) -> 1629719359 (7919 B) adds `clampVector`; ViewFeel 604165972 (19617 B) -> 869582038 (19929 B) uses it and exports `ViewFeel.breath`; ViewGun 408995289 (12593 B) -> 1732764681 (12492 B) uses both. InputCamera/ 290/0, Characters/ 259/0 (2 skipped). The rest (stride bob, sway lag, inertia, run carry) are different numbers in the two files, not copies |

CameraController carries both switches in one edit: 321486699 (59776 B) -> 831888873 (61262 B).

### Item 4, my decision items
| Finding | Pick | Built? |
|---|---|---|
| cg#8 "Auto" quality | one shared Auto resolver (small screen -> Low, else Medium / High) for FX, puppets, paint and the map; report the resolved tier | no (changes what phones draw): for the user, needs a phone check |
| cg#21 rocket / fireball FX | pass the tier's count scale and max distance into PlayExplosion and the rocket emitters | no (look on Low / Medium): for the user |
| cg#57 voice priority | never steal the local player's own 2D voices (hurt, hit markers, UI); about 24 voices on touch | no (audio feel): for the user. Measured: 78 steals in the first minute of a lobby with the bot round |
| cg#58 stolen charger loop | after cg#57: restart a stolen remote charge loop only when a voice is free | no (needs #57 + a listen) |
| shared#4 spread seed | accept knowingly now (written down here), add a server aim-statistics signal later | no (server, audit-server / SecurityService) |
| shared#34 live log level | `LiveLevel` attribute on Shared.Utilities.Log: outside Studio a VM starts at it when it names a level; unset = "Info" (today's) | BUILT: Log 3397393290 (6567 B) -> 4245338862 (7447 B); spec Audit/Gameplay/LogLiveLevel 273569998 (1547 B) 3/0; Foundation/Log 13/0. Recommend "Warn" at launch |
| shared#39 UpdateLog | the list and its blocks are frozen (nothing writes them; UpdateLogModel only reads and copies) | BUILT: UpdateLog 1802532562 (5046 B) -> 2968384435 (5404 B); spec Audit/Gameplay/UpdateLogFrozen 1199833325 (1294 B) 2/0; UpdateList/ 81/0. The ten sample cards are yours to replace (one promises a 3-second shield; PlayerConfig says 1.6) |
| shared#41 other creators' textures | upload your own copies of the three ShotVfxConfig textures (lines 98-100, 675-688) | no (your upload); I can wire the ids |
| shared#44 loading screen 10 s minimum | your 10-08 pick stays; recommend MinSeconds about 3-5 s for returning players | no |

### "Remove Ranked" (the user 13:5xZ; ROUND4.md "Added 13:5xZ"): LIVE 22:5xZ (after audit-server's switch, live 22:38Z)
My part: RankedController does nothing while `RankedConfig.Enabled = false` (audit-server's switch; live: false). With the
switch off it starts no RankedStatus / RankedLeaderboard listeners and lists no ranked playlists, so the Menus Play
screen, which hosts the panel only when there are ranked playlists, shows none. JoinQueue refuses "Disabled" without
sending a request, and a new `:IsEnabled()` lets the peers read the switch. Unset reads as on, as before.
The other ranked client bits belong to their owners: UIController / Menus (audit-hud-ui); GamemodesController /
MatchmakingModel (audit-lobby-ui).
Window (build lock 22:54:51-22:59:04Z, studio 46e3ce5c; AgEdit / AgSpecRun reinstalled first, same bytes as `tools/`):
- RankedController 2466693460 (10266 B) -> 2926302451 (11375 B): dry run, then the write, both on the after-checksum
  computed offline before the window (`round4/ranked/push_ranked.lua`).
- New spec `Audit/Gameplay/RankedOff` 1167448612 (3818 B). Its stand-in RankedConfig now answers Enabled itself
  (fixed 21:1xZ: the first draft fell through to the real config, so the "unset" test would have read the live false).
- Specs: Audit/Gameplay 43/0/0 (RankedOff 2/0 included), Menus/RankedPanel 3/0.
- Rollback: `round4/rollback_round4.lua` now has 12 edits (RankedController first) and REMOVE_SPECS also removes
  RankedOff.spec; proven offline (each after-copy back to its before; all 12 afters are live).
- The same window checked my after/ copies against the place: 45 of 50 live; the other 5 (BaseFields, MapView,
  MinimapView, MapController, MovementController) are at my Modular after-checksums (modular/PLAN.tsv), as the lead
  already counts them. after/ now also holds RankedController and the Round 4 specs (52 copies).

### Round 4 spec runs (filtered, inside my locks)
Window 2: Hud/Emote 25/0, Audit/Lobby/ModularReads 11/0, Audit/Gameplay 37/0, Foundation/Log 13/0, UpdateList 81/0,
Weapons/Recoil 15/0, InputCamera 290/0, Characters 259/0 (2 skipped). Window 3: Audit/Gameplay 41/0, InputCamera 290/0
(its InputProcessor spec takes the new second value), Mobile 1/0.

### Round 4 rollback
`round4/rollback_round4.lua`: every Round 4 edit back to its before, newest first, each gated on its Round 4 after,
all or none (a dry run of every edit first): 11 scripts. Its dry runs in Studio gave back every before (the eight of
windows 1-2 at 13:22Z, window 3's three at 13:43Z). Run it FIRST
(before skips/, deadspecs/, decisions/, modular/ and rollback.lua). `REMOVE_SPECS = true` also removes the Round 4
specs.

## Dead specs (DEAD_SPECS.md, plan "Make it tested"; 2026-11-13 06:07-06:18Z, Studio a07c2427-...)

My 23 candidate lines (about 80 names) from the lead's naive scan. Each was triaged three ways. First, the spec lines
that use the name were read. Second, all 1,235 non-spec scripts were scanned for the name as code writes it; that
includes Tests support modules such as PaintFixtures, and dynamic names were searched by their pieces ("Bank_",
"FpsViewModel_"). Third, every guard that makes a case return early or `t.skip` when something is missing was checked
against the place as it is now.

What counts as a live check:
- A name the code under test, or the spec's own fixture, builds at run time is a false positive.
- A positive lookup (`never.toBeNil`, or a property read that errors on nil) proves itself in the green suite.
- An absence check (`toBeNil`) counts only if the same name is also found positively. Otherwise it could never fail.

**Outcome: 21 lines are runtime- or spec-made (no change), 1 is a deliberate absence check (no change), and 1 renamed
thing was repointed (MapHint "Loadout"; 1 spec edited, 4 passed / 0 failed / 0 skipped).** Triage also found one spec
that never runs: DodgeRollReequip, left as is (see below).

| Spec (Tests.) | Names | Outcome | Why |
|---|---|---|---|
| Maps.BaseFields | BaseFieldColliders | runtime | BaseFieldController builds Workspace.BaseFieldColliders; read after `controller.Apply` |
| Maps.SpecFixture | TestArena | **kept: live absence check** | the 10-18 removal guard. `mapsFolder()` is the real maps folder (case 1 finds SpecArena in it), so it fails if a TestArena model, rotation entry or boot map comes back. Deleting it would weaken a live check |
| Characters.Puppet | LeftFoot, SwimGhost | runtime | the R15 kid skeleton (AvatarRig / Mannequin) and Puppet's swim Highlight; both positive |
| InputCamera.FpsViewModel | FpsViewModel_*, _Blaster, _AutoBlaster, Cuff, Glove | runtime | rig = "FpsViewModel_" .. CameraConfig Rigs[gun] (InkPistol "Blaster", rifles "AutoBlaster"; templates ReplicatedStorage.FPSViewModels); Glove / Cuff are its ArmLook parts. The toBeNil at 296 (Blaster, after the grenade) and 304 (AutoBlaster, after Hide) are rigs the same case finds positively |
| InputCamera.ViewFeel | FpsViewModel_AutoBlaster | runtime | the InkAK rig |
| Paint.Replication | Ramp | spec fixture | PaintFixtures' test map |
| Paint.TurfGrid | Wall, Ramp | spec fixture | PaintFixtures |
| PaintVisual.RendererCore | InkPaintFallback | runtime | DecalFallback's plates folder; the toBeNil after SetForceFallback(false) pairs with a positive |
| AudioFX.FxUnits | Bank_230_40_90#1-3, Mist, InkFxScreen, InkFxGrade | runtime | Particles' banks and emitters (Mist from FXConfig), ScreenFx's gui and grade; absences pair with positives |
| AudioFX.SpeedLines | InkFxSpeedLines | runtime | SpeedLines' gui (found, then gone on Destroy) |
| AudioFX.CoinDrop | CoinBonusBurst, Flare | runtime | CoinDrop |
| AudioFX.ShotVfx | InkTrail, FieldPoint0/1, RiseDrops, SlamShockwave, RainStreaks, InkStreak, ShotVfxAnchor | runtime | ShotVfx / SpecialVisuals / ShotVfxConfig; ShotVfxAnchor's toBeNil is ShotVfx's own anchor cleaned up |
| AudioFX.AudioBuses | Master, Glue | runtime | AudioController's buses; the UI / Music no-Glue checks pair with the SFX Glue positive |
| SuperJump.Map.MapHint | Loadout | **repointed** | below |
| SuperJump.Map.MapDiorama | Overlay, HomeRing, MarkerYou, Pin1 | runtime | MapView's overlay; `marker()` finds StarterGui.UI.StageMapScreen.Screen.Marker1, so the cases run |
| SuperJump.Map.JumpMarkers | InkSuperJumpMarkers, Column | runtime | JumpMarkers |
| SuperJump.Map.MarkerMotion | Overlay, Marker1/2/BaseSplat, Marker1/3Ring, ArcInk, ArcDots, LandRing, GroundRing, InkCursor, Dash1, Cursor, MapToast | runtime | MapView / MarkerFx; `marker()` finds Marker1 |
| QA.Probe.ThreeHitSplat | ActiveMap, HumanoidRootPart | runtime (Play) | opt-in live probe; `t.skip` in Edit by design |
| QA.Regression.DodgeRollReequip | ActiveMap | runtime (Play) | but see "Found while triaging" |
| QA.Regression.WeaponSwitchRate | ActiveMap | runtime (Play) | `t.skip` in Edit by design |
| QA.Scenario.QuitEdges | ActiveMap | runtime (Play) | `t.skip` in Edit by design |
| SettingsSystems.BackgroundMute | Master, SFX | runtime | AudioController's buses |
| Audit.Gameplay.MapQueryCache | PadA, PadB | spec-made | its own `part()` helper builds them (mine) |

Other early-return guards in these specs were checked against today's place and found to run:
- BaseFields' map validator needs ServerStorage.Maps.SpecArena, which TestRunner holds for every run.
- MapHint's `group311()` finds Drafts.StageMapScreen_Group311, `hudTemplates()` finds the live GameplayHUDScreen, and
  `layoutCards` finds GameplayHUDNew.Cards.
- MapDiorama's and MarkerMotion's `marker()` finds Marker1.
- The "Source is readable in Edit-mode runs only" guards (FpsViewModel, ViewFeel, MapDiorama) run in the Edit-mode
  suite.

ViewFeel's `ViewFeel.part(...)` guards are feature switches, not missing things, and were left alone.

**The one edit: `ServerStorage.Tests.SuperJump.Map.MapHint.spec` 3718660490 (17213 B) -> 3762735213 (17403 B).**

Before: the case "clears the designer chrome, the HUD loadout and the touch column..." looked for the old HUD's
`Loadout` first and fell back to `GunSlots`. `Loadout` is in no template. GameplayScreen has listed it in
RETIRED_PARTS since the 10-29 old-HUD cleanup (stage 8b) and only hides it, so the lookup could never hit and its
bottom-centre touch branch never ran.

The edit:
- reads GunSlots only, with `t.expect(loadout).never.toBeNil()` (it was an index-on-nil error);
- computes `cardRow` without the always-true flag;
- removes the dead branch;
- adds a dated header line.

On today's template the case takes the same path as before (card row, TouchSlots), so no check is weaker.

Run inside my lock (06:16:54-06:17:35Z): SuperJump/Map/MapHint 4 passed, 0 failed, 0 skipped.

Records in `deadspecs/`:
- `push/ds1_maphint.lua`: the dry run.
- `push/ds1_maphint_write.lua`: the write, pinned to the after checksum.
- `rollback_deadspecs.lua`: reverse hunks, gated on 3762735213 and expecting 3718660490. Its dry run in Studio gave
  back 3718660490 (17213 B).

Lookups only, no other writes. AgEdit / AgSpecRun were reinstalled for this Studio (same bytes as `tools/`).

**Found while triaging (no change; for the lead / user):**
- `QA/Regression/DodgeRollReequip.spec` can never run, even live. It skips while no WeaponConfig weapon uses the
  Dualies archetype, and none has since the Ivory arsenal (10-03). Its skip message says so, so it does not pretend to
  pass. Keep it while the unused Dualies archetype is kept; drop the two together if the user retires it (PLAN.txt,
  "Retired weapons" check).
- A code note, not a spec, outside my files: `MatchHud.Screens.StageMapScreen` line 863 keeps its key bar clear of HUD
  parts named "Loadout" and "HealthBar". Both were retired 10-29, so on today's HUD that list finds nothing. This may
  only matter for the classic Group 311 design, since the live Teleporting design runs the map without that panel. The
  owner of StageMapScreen should judge it.

## Skips re-read (2026-11-13 06:2x-06:5xZ: after the final playtest passed)

The lead asked for every finding marked skip to be checked again. Any real code bug can be fixed now, under the
overnight lock, if a minimal spec can prove it without a live check. These stay deferred: note-only items, decisions,
device checks, and anything in a peer's hot file.

Each skip and each open part of a "part" was re-read against `findings/` and today's code, and the likely ones were
traced.

**One qualified: cg#52, the mouse button a key capture took.**

The bug: the capture keeps the Settings panel busy (`IsCapturing`) until that button comes up, so its click cannot press
the panel's buttons. Live readers: SettingsFinal, FinalRows, SettingsInkShot. If the window lost focus while the button
was down, the release could be lost. The panel then ignored its own buttons until that same button was clicked again.
After a right- or middle-button capture, the user would have to know to right- or middle-click.

The fix: the hold now also ends on `UserInputService.WindowFocusReleased`. The normal release path is unchanged, apart
from also dropping the focus watch.
- `KeyBindsController`: 1067045808 (16042 B) -> 426793604 (16633 B). That is 2 hunks: the code and one API doc line.
- New spec `Audit/Gameplay/KeyCaptureFocus.spec`: 2140121729 (4539 B). It compiles KeyBindsController from its Source
  with stand-in UserInputService, ContextActionService and GuiService, then presses, releases and blurs.

Results, all inside my lock (06:44:44-06:45:58Z):
- Before the fix the new spec failed 1 of 2: the focus case, still busy after the blur. This is the "fails without
  the fix" proof.
- After the fix: KeyCaptureFocus 2/0, InputCamera/KeyBindsRuntime 10/0, Audit/Gameplay 29/0.

Records in `skips/`:
- `push/s1_keybinds.lua` (the dry run), `push/s1_keybinds_write.lua` (the pinned write), `push/s1_create_spec.lua`.
- `specs/KeyCaptureFocus.spec.lua`.
- `rollback_skips.lua`. It is gated on 426793604 and its dry run in Studio gave back 1067045808. Run it BEFORE
  `rollback.lua`, which expects 1067045808.

**Re-checked, still skip (sharper reasons, no change):**
- cg#58, a stolen charger loop stays silent. ChargerCharge allows 2 loops. Restarting a stolen one on the next Hold
  telegraph would steal another charger's loop every 0.5 s. A fix needs the voice-priority rule (cg#57, a design call)
  and a listen.
- cg#61, "Alive overwritten by a callback". Nothing in client or shared code calls `ProjectileRenderer:Cancel`, so no
  step callback can turn Alive back on. Stale pools matter only after Stop.
- cg#60, the Combatants watcher. CharacterService makes `ReplicatedStorage.Combatants` once per server and nothing
  replaces it, so a one-time watcher is enough today.
- cg#47, ScreenFx under CurrentCamera. Nothing replaces `Workspace.CurrentCamera`; only ViewportFrame cameras are set.
- cg#46, frames counted instead of seconds. Changing it changes the look at low frame rates (the Puppet half is a hot
  file).

**The 57 skips by reason** (part items' open halves listed after):

| Reason | Count | Findings |
|---|---|---|
| Needs a device, the MicroProfiler or a check first (perf, phone, memory, map, determinism) | 17 | cg#9, #10, #22, #23, #26, #27, #29, #30, #33, #49, #54, #59, #61; shared#11, #22, #28, #31 |
| Note only: works today, "when next touched", or style | 20 | cg#34, #39, #44, #46, #47, #48, #56, #63, #64, #69, #70, #71; shared#20, #21, #26, #27, #30, #35, #42, #45 |
| A decision for the user, an owner or design | 10 | cg#8, #21, #38 (the user's skip), #57, #58; shared#4, #34, #39, #41, #44 |
| Hot peer files, deferred | 9 | cg#14, #15, #17, #18, #41, #42, #50, #51; shared#24 |
| Depends on the server | 1 | cg#66 |

Open halves of the "part" items:
- cg#2: a phone.
- cg#24, #53: perf / look.
- cg#28: a renderer refactor plus a look check.
- cg#52: per-key saves need audit-server's contract.
- cg#60: PlayerGui is by design.
- cg#67: perf / look / device.
- cg#45: AvatarKid is hot.

## How edits were made

- `tools/pull.lua` (stored in Studio as `ServerStorage.DevTools.AgPull`, not Archivable) prints sources to the Studio log;
  `tools/unpull.py <TAG> pull` rebuilds them and checks bytes + checksum: `before/` holds those exact copies.
- `tools/hunks/*.lua` hold every edit as `[==[old]==], [==[new]==]` pairs (4 spaces = a tab; `<T>` = a tab in raw hunks).
  `tools/apply_hunks.py` builds the after-file and its checksum locally; the same hunks are typed into
  `ServerStorage.DevTools.AgEdit` (`tools/agedit.lua`), which refuses unless the live checksum is the expected before,
  every old string matches once, the result compiles and keeps `--!strict`, and the result's checksum equals the local
  build. So every `after/` file is byte-identical to Studio.
- For one short window, `tools/make_batches.py` packs the same hunk files into `tools/push/batch_*.lua`: 0 reinstalls the
  helpers, 1 is a read-only checksum check of every target, 2 / 3 / 5 push the Medium / hot edits (an AgEdit dry run of
  every edit in the batch first: nothing is written unless all pass), 4 creates the new specs (all checked first).

## High

- **client_gameplay#1 (fixed)** `MatchTripController`: the 25 s give-up (`checkReturnGiveUp`, was inline in `step`) now
  also clears `ReturnShown` and `LeaveAsked` and marks `ReturnGaveUp`, so the LOBBY button (`leaveRoute` "Return" /
  "Vote") and L (`hudLeaveRoute` "Leave") ask again; the same phase does not cover the screen again by itself
  (`ReturnGaveUp`, cleared on the next phase); the match HUD's notification pill says "Couldn't reach the lobby. Press
  LOBBY to try again." (`ReturnFailedText`) through the existing `UIController:ShowCallout("Toast")` path (no new UI).
  `nextMatch()` (vote servers) clears a stale `ReturnShown` / `ReturnShownAt` unless the return screen is still up
  (then its give-up timer clears it; clearing it there would strand the screen). `Inspect()` gains `ReturnGaveUp`.
  Spec hooks: `_state`, `_checkReturnGiveUp`, `_noticeUi`. Spec `Audit/Gameplay/MatchTripReturnGiveUp` fakes a failed
  return and checks LOBBY sends one `RequestMapVote "Lobby"` + the cover and L is "Leave" afterwards (fails before the
  fix: no `_checkReturnGiveUp`, and `leaveRoute` stays nil).
- **shared#1 (fixed)** `MapController`: the full step's own spawn pad is kept per map and team (`ownSpawnPad`, spec hook
  `_ownSpawnPad`): looked up again when the map or team changes, when the pad left the map (streamed out), and while
  there is none at most every 1 s.
- **shared#13 (fixed, with #1)** `MapQuery.getTagged` (and every getter on it) caches per map and tag while the map is in
  the DataModel; an entry is used only while the tag's count in the place (`#CollectionService:GetTagged(tag)`) is
  unchanged and every cached instance still has the tag inside the map, so adds / untags / destroys show at the very next
  call; `DescendantAdded` (deferred) clears a map's entries for a tagged part moved in from elsewhere; maps that left
  the DataModel are dropped when a new map is cached; at most 16 maps. Unparented fixtures are walked as before. Callers
  get new arrays. API kept; `_cacheStats()` / `_clearCache()` added for specs. Known gap (written in the header): a
  rename inside a cached map does not re-sort it. Spec `Audit/Gameplay/MapQueryCache`.
- **client_gameplay#2 (header fixed; phone: needs a device)** `TurfRaster` header no longer says this place cannot use
  EditableImage: the audit's playtests logged the "EditableImage" mode on both maps, so "Runs" (Frames) is only the
  fallback. The phone cost of the round minimap was not measured.
- **client_gameplay#3 (cleared; needs a device for phones)** the same playtests logged PaintRenderer on its EditableImage
  path, so ink is not on the decal fallback in Studio; the header was the stale part (fixed above).

### Spec results after the Highs (12:54-12:58Z, filtered, Studio under heavy swap)

- Audit/Gameplay 8/0; MatchEnd/MatchServerLobby 16/0; Hud/InspectPill 13/0; Damage/SpawnModel 15/0; Match/FlagBases 2/0;
  SuperJump/Map 85/0; Hud/MinimapRound 17/0; Modes/FreeForAll/FfaTestingMap 14/0.
- Loading/LoadingArrival 28/1: "READY held to the trip's 10 s minimum" got 5.70 s, wanted >= 6.03. The spec stamps
  `ShownAt = DateTime.now() - 3000` (wall clock) and then steps a fake clock, so a slow Studio between the two shortens
  the remaining hold: a timing spec under load, and it runs no code I changed (LoadingScreen.V2 untouched then).
- Maps/ 115/1: TidewaterPlaza "TestingMap validates without errors" (the TestingMap template has 23 errors).
  MapValidator never modifies the map, so the cache hands it exactly what the walk did. **Confirmed 22:20Z**
  (`tools/push/testingmap_check.lua`, under my lock): `MapValidator.Validate(ServerStorage.Maps.TestingMap)` with the
  MapQuery cache on (6 walks, 4 hits) and with it bypassed (every getTagged walks) gives the identical report, timings
  aside: "FAILED (23 errors, 860 warnings) - 403 parts (355 geometry), 4 spawn pads, 1758 paint faces". The 23 errors are
  the template's own geometry: 1 Paint.UnsupportedShape (a Cylinder Part tagged PaintSurface), the rest
  Geometry.ZFighting (overlapping tops within 0.32 studs) and Geometry.SharedSidePlane (coincident side faces). An
  EXISTING failure, not the cache (the cached run was 15.0 s, the walking one 37.7 s).

### Spec results after the Medium + hot push (22:0x-22:2xZ, filtered, one run at a time under my lock)

- Audit/Gameplay 18/0; InputCamera/ 290/0; CrossPlatform/ 92/0 (1 skipped); Squid/SquidForm 8/0; Weapons/ 365/0
  (10 skipped); Characters/ 259/0 (1 skipped); Loading/ 112/0 (LoadingArrival passes now: its 12:5xZ failure was the
  wall-clock timing under load); Menus/ 305/0 (2 skipped); SettingsSystems/ 52/0; Hud/CrosshairSettings 19/0;
  Hud/MinimapRound 17/0; Hud/HudPolish 12/0; Hud/InspectPill 13/0; AudioFX/ 198/0 (1 skipped); SuperJump/Map 85/0;
  Grates/GrateMaps 7/0; Core/Loader 18/0; Foundation/Net 34/0; Damage/MapReady 17/0; Paint/Replication 4/0;
  MatchEnd/MatchServerLobby 16/0; Movement/Slide 15/0; Admin/FrozenState 9/0; Quests/QuestBurst 13/0; Lobby/LobbyPlate
  23/0.
- Maps/ 114/2: (1) MapGeometry "parses PaintFaces lists" pinned the old parseFaceList (`parseFaceList("Top,Roof")` was
  nil): shared#15 changes that on purpose (the known faces stay, as the runtime reads them; the validator still reports
  "Roof" through getPaintFaces' bad token), so the spec is updated (contract: a fix that changes a pinned behaviour updates
  its spec): `ServerStorage.Tests.Maps.MapGeometry.spec` 3921155361 (11084) -> 2476018252 (11260), one hunk
  (`tools/hunks/MapGeometrySpec.lua`); Maps/MapGeometry 17/0 after it. (2) TidewaterPlaza "TestingMap validates without
  errors": the TestingMap template's 23 errors (existing; see the cache-bypass check below).
- The weapon-inspect session checked the 7 hot hunks read-only at 22:11Z (exactly what was agreed) and keyed its own
  rollback gates on this folder: keep `before/` and `rollback.lua` byte-for-byte until the batch is signed off (its
  rollback_r2.lua refuses until mine has run: mine first). FP / TP polish were told; TP polish's three text hunks in the
  two controllers still match once in `after/` (weapon inspect checked).

## Medium (drafted 13:05-13:35Z; pushed 22:0xZ, checksums in the table above)

- **client_gameplay#11 (fixed)** `Shared.Core.Loader` gains `LoadOptions.ContinueOnStartError` (opt-in; the server's
  boot is unchanged): a Start that throws or yields is logged (Warn), listed in `report.StartErrors`, and the later
  units still start; require / Init stay fail fast. `Client.Bootstrap` passes it and writes `BootError = "Start
  failed: <units>"` while BootState still goes Ready (so ClientReady is sent and the rest runs). The loading screen's
  existing "Something went wrong. Rejoin if the game doesn't start." still shows for a Failed boot (require / Init).
  Spec `Audit/Gameplay/LoaderStartErrors`.
- **client_gameplay#12 (fixed)** `MatchTripController`: MatchLoadedIn goes through one `sendLoadedIn` (once per
  arrival; `LoadedInSent`, reset by the Studio trip's return): from the reveal (the mode line, blur release and
  return picture are now inside a pcall, so they can't stop it), from Start when the Match screen revealed before Start
  ran (a slow boot), and after `LoadedInFallback` = 50 s on a live match server whose screen never revealed as a Match
  arrival. Spec `Audit/Gameplay/MatchTripLoadedIn`. (#53 in the same push: a failing step warns every 5 s, not every
  frame.)
- **client_gameplay#16 (fixed where it's mine)** `InputController`: `processor:Update(math.min(dt, 0.1))`. Movement was
  already safe (MovementCore sub-steps; `Slide.StepDip` clamps to [0, CameraDip]). WeaponController / CVC /
  FpsViewModel: with the hot files (last).
- **client_gameplay#20 (fixed)** `SpecialVisuals`: a canister goes 10 s after its throw without a Cloud, a cloud 2 s
  after its storm's Duration without a CloudEnd; `SubSpecialController` clears bombs and specials when MatchPhase
  becomes Results / Resetting / Lobby / Waiting / Loading; `JumpMarkers`: a Charge mark goes 5 s past its charge time
  without a Launch / Cancel; `FXController` (inline: its top level is at the 200-local limit) stops the storm rain and
  remote charger loops at the same phases. Spec `Audit/Gameplay/LostEndEvents`.
- **client_gameplay#24 (fixed, part)** `SubSpecialController`: the aim resolves the sub's definition once per frame
  (`canAimBomb` returns it) instead of twice. The arc is still predicted every frame (skipping it while the aim is
  still needs a measurement: not done).
- **client_gameplay#25 (fixed)** `FXConfig.Quality.Low.MaxBanks` 4 -> 6 (a team match has 5 ink colours: banks were
  evicted and their live particles vanished).
- **client_gameplay#28 (part 2 fixed)** `PaintController`: only BasePart additions / removals under the map queue a
  layout refresh (the renderer's own Textures counted as map changes). Part 1 (repaint faces in place after a
  snapshot) is a RendererCore rewrite: not in this batch.
- **client_gameplay#31 (fixed)** `MinimapView` card mode: a dot for every ally and enemy (frames made on demand past the
  first 12), allies first. Spec `Audit/Gameplay/MinimapCardDots`.
- **client_gameplay#32 (fixed)** `MapView`: the diorama pin's Hit button has a `UISizeConstraint` MinSize 44 x 44
  (invisible; at 1080p the marker is far bigger, so only small screens change).
- **client_gameplay#35 (fixed)** `MovementController`: F6 toggles the debug overlay only in Studio or for an admin
  (`Keys.PlayerAttributes.IsAdmin`); `SetDebugOverlay` is unchanged.
- **client_gameplay#36 (fixed)** `MovementController.onCharacterAdded`: `inputControllerJumps = 0`.
- **client_gameplay#37 (fixed)** `SettingsController` / `KeyBindsController`: for 3 s after a save, a sync whose value
  for a sent key (or whose binds) differs from what was sent is ignored for it; the server's value wins once it matches
  or the 3 s are over. Plus `:Flush()` on both (audit-hud-ui's client_ui_hud#24: the Settings SAVE sends at once;
  also client_gameplay#52's "flush on panel close"). audit-hud-ui confirmed 22:2xZ: its SAVE calls both (KeyBinds in a
  pcall, only when Flush exists); #24 complete on both sides.
- **shared#10 (fixed)** `LoadingScreen.V2`: the Match roster counts as settled when the Roster stage timed out or the
  match is live (it held the screen up to the 45 s cap for a seat whose player left).
- **shared#12 (fixed)** `PaintTransport.Client()` warns once (running game only) when Net.Client is not initialised:
  that client would never get paint. Behaviour otherwise unchanged (Edit / specs stay silent).
- **shared#14 (fixed)** `BaseFields`: a BasePart added under the active map's forcefield folder later (a client's
  streaming join) re-reads the fields at once, not after RescanInterval.
- **shared#15 (fixed)** `MapPaint` reads PaintFaces like `Paint.SurfaceMapping`: any case, an unknown name skipped
  (and still reported to the validator), a non-string value ignored (every face). Bots' NavBuilder now sees the faces
  the match paints. Spec `Audit/Gameplay/MapPaintFaces`; the existing `Maps/MapGeometry` spec pinned the old parse and is
  updated (one hunk, see the spec results).

### Lows done with the Medium batch (same push)

- **client_gameplay#45 (fixed)** `PaintController.MapAck`: `_done` is a plain table, pruned of maps that left the place
  when a new map is confirmed (a weak Instance key could vanish while the map lived).
- **client_gameplay#53 (part)** `MatchTripController`: a failing step warns every 5 s, not every frame.
- **client_gameplay#55 (fixed)** `LoadingController.pollPictures` reads `loading` into a local and returns when it is
  gone.
- **client_gameplay#60 (part)** `FXController`: the wake / glow accumulators (`updateLocal` / `updateRemote`) take at most
  0.1 s per frame. PlayerGui looked up once: by design (Start must not yield).
- **client_gameplay#67 (part)** `MapController`: the pad cursor takes at most 0.1 s of stick per frame.
- **shared#18 / #19 (fixed)** `Net`: a handled client-to-server message without a validator warns (throttled), and a
  failing admission filter warns (still fail open); `Net.Server.MissingValidators()` lists unvalidated handled names
  (audit-server may call it from its Bootstrap after the services start).
- **shared#23 (fixed)** `ArchetypeRegistry.Exists(archetype)`: whether the module is there, without requiring the client
  prediction code (audit-server switches WeaponService / GunGameMode to it).

## Hot files (peers' builds; each hunk OK'd by "Weapon inspection animations plan" at 14:0xZ)

- **client_gameplay#13** `CameraController`: right before `camera.CFrame = cframe`, a pose (or fov) that is not finite
  is not written; last frame's pose stays, `followRig = FollowRig.new()`, `FirstPerson.reset(firstPerson)`, and a NaN
  yaw / pitch go back to 0 / PITCH.Initial. Inline (the script is near Luau's local limit); followInput / closeUps /
  boomModifiers / lastFollow untouched (weapon inspect's request).
- **client_gameplay#16** `WeaponController`: `current:Predict(math.min(dt, 0.1))` only (scoped at weapon inspect's request:
  the inspect keeps its own clock and clamp); `CharacterVisualController.onRenderStep`: `dt = math.min(dt, 0.1)` after the
  frozen return. FpsViewModel / the first-person frame already get the camera's MaxFrameDt (0.1) dt.
- **client_gameplay#19** `CVC.Binder`: each record's Id watch is a named Maid slot of its folder maid (emptied in
  removeRecord), each player's maid a named slot of the binder's maid (`maid:Remove` on leave: Destroy, as Cleanup did).
- **client_gameplay#43** `CVC.onUnbind`: `aims[id] = nil`; `CVC.InkColors`: one slot per colour value name.
- **client_gameplay#40** `CVC.TeamOutline` / `TeamOutline.Budget`: comments only (the 31-Highlight limit; the budget stays).
- Not touched (weapon inspect's / polish files): FollowRig, FirstPerson, FpsViewModel, ViewFeel, ViewMotion, Puppet,
  CameraConfig, CharacterVisualConfig, RecoilConfig, ViewFeelConfig, Shared.Weapons.Recoil, Shared.Characters.*.

## Every finding (outcome)

Counts (107 findings in my piece: client_gameplay 71, shared 36), current at 2026-11-13 13:44Z (after Round 4):

| Outcome | Count | Findings |
|---|---|---|
| fixed | 37 | 26 in the batches (4 of them in hot files with the weapon-inspect session's OK, 1 comment-only); 7 settled later: shared#5 (Overnight decisions row 10), shared#25, #29, #46, #47 and cg#62, #65 (Modular); Round 4: shared#24, #34 (switch), cg#50, #51 (switches). cg#45 stays fixed: Round 4 closed its AvatarKid half as not a bug |
| part | 8 | cg#2, #24, #28, #52, #53, #60, #67; Round 4: shared#39 (frozen; the text is the user's) |
| cleared | 5 | cg#3: no bug, the header was stale; Round 4: cg#66 (verified both sides), cg#49 (negligible on PC), shared#22 and #31 (no grates or rails on any map) |
| skip | 48 | reasons in "Skips re-read"; Round 4 measured the PC half (see "Round 4"): the phone half owed |
| for audit-server | 8 | cg#4, #5, #6, #7, #68; shared#16, #32, #33 |
| for the lead | 1 | shared#37 |


Legend: fixed / part (what is done and what is not) / skip (reason) / for audit-server / for the lead / hot (peer files,
with the weapon-inspect session's OK).

### client_gameplay
| # | sev | outcome |
|---|---|---|
| 1 | High | fixed (MatchTripController give-up clears the return; pill notice) |
| 2 | High | header fixed (TurfRaster); phone cost: needs a device |
| 3 | High | cleared (EditableImage path logged on both maps; header fixed); phones: needs a device |
| 4 | Med | for audit-server (RequestWeaponFire checks are server-side); nothing on the client |
| 5 | Med | for audit-server (admin exemptions from the server's own list); the client reads the attributes by design |
| 6 | Med | for audit-server (rate limits, finiteness, server-clock cooldowns, bomb origin) |
| 7 | Med | for audit-server (rate limits, MapId check, roster timeout, settings / binds validation) |
| 8 | Med | skip: decision + device (what "Auto" resolves to changes what phones draw). R4: listed for the user (one shared Auto resolver; needs a phone) |
| 9 | Med | skip: needs the MicroProfiler (FXController per-frame lookups; the module is at Luau's 200-local limit). R4 PC: FXController 0.178 ms/frame with 11 combatants: phone owed |
| 10 | Med | skip: needs a device (coin pooling / tier counts change Low's look). R4 PC: a 1,000-coin burst = one 32.8 ms frame + 0.9 ms/frame for 6 s (rare): pooling owed with the phone |
| 11 | Med | fixed (Loader ContinueOnStartError, client Bootstrap) |
| 12 | Med | fixed (MatchTripController sendLoadedIn: once, fallbacks, pcall'd mode line) |
| 13 | Med | hot: CameraController NaN guard (OK'd by weapon inspect) |
| 14 | Med | skip: by design the rig keeps running in first person ("its springs stay warm for the way back"); skipping the probe changes the way back; needs the MicroProfiler. R4 PC: CameraController 0.148 ms per frame: phone owed |
| 15 | Med | skip: needs the MicroProfiler (AimTargets rebuild). R4 PC: inside CameraController 0.15 ms: phone owed |
| 16 | Med | fixed (InputController pad look clamp); movement already safe (MovementCore sub-steps, Slide.StepDip clamps); FpsViewModel / CVC first-person frame already get the camera's 0.1 s clamp; hot: WeaponController `Predict(math.min(dt, 0.1))` (scoped at weapon inspect's request) + CVC.onRenderStep clamp (OK'd) |
| 17 | Med | skip: needs the MicroProfiler (first-person allocations). R4 PC: CharacterVisualController 0.11-0.16 ms/frame: phone owed |
| 18 | Med | skip: needs the MicroProfiler (WeaponController per-frame rebuild). R4 PC: WeaponController 0.05-0.08 ms/frame: phone owed |
| 19 | Med | hot: CVC.Binder record / player maids via Maid slots (OK'd) |
| 20 | Med | fixed (SpecialVisuals end times, SubSpecialController match-end clear, JumpMarkers charge expiry, FXController rain / charger loops) |
| 21 | Med | skip: changes what Low / Medium draw (rocket fire and smoke): the user's call. R4: listed for the user (look on Low / Medium) |
| 22 | Med | skip: needs the MicroProfiler (quantised fades change the look slightly). R4 PC: ProjectileRenderer 0.157 ms/frame in total: phone owed |
| 23 | Med | skip: "measure first": needs the MicroProfiler / a phone. R4 PC: ProjectileRenderer 0.157 ms/frame: phone owed |
| 24 | Med | part: one sub definition per aim frame; the arc is still predicted every frame (needs measuring) |
| 25 | Med | fixed (FXConfig Low MaxBanks 4 -> 6) |
| 26 | Med | skip: needs a device (EditableImage per-frame flush). R4 PC: flush max 15.66 ms at join, 0.08 ms/frame average: the one-image-per-frame question needs a phone |
| 27 | Med | skip: needs a device to measure; the grid re-lays 0.25 s after the bound map goes; clearing the renderer pages is a RendererCore change. R4 PC: 27 MB of pages (High) until the next snapshot: phone owed |
| 28 | Med | part: PaintController only re-lays on BasePart changes; repaint-in-place after a snapshot not in this batch |
| 29 | Med | skip: needs the MicroProfiler. R4 PC: SplatGenerator 0.54 ms/frame with 10 bots painting, Sort 9.4 us per stamp: phone owed |
| 30 | Med | skip: perf refactor (dirty rows) without a measurement. R4 PC: no refreshes while undeployed; duel 96 x 128, 23 refreshes in 38 s: big-map phone check owed |
| 31 | Med | fixed (MinimapView card dots on demand, allies first) |
| 32 | Med | fixed (MapView Hit MinSize 44 x 44) |
| 33 | Med | skip: perf (the per-frame pad walk is gone with shared#1). R4 PC: MapController 0.07-0.08 ms/frame: phone owed |
| 34 | Med | skip: note only (no change now, per the audit) |
| 35 | Med | fixed (F6 only in Studio / for admins) |
| 36 | Med | fixed (jump presses reset on a new character) |
| 37 | Med | fixed (Settings / KeyBinds stale-sync grace; + Flush for audit-hud-ui's client_ui_hud#24) |
| 38 | Med | skip: owner pick |
| 39 | Med | skip: note only (require-time work refactor; a failing Start no longer stops the boot, #11) |
| 40 | Low | hot: comments only (OK'd) |
| 41 | Low | skip: needs the MicroProfiler. R4 PC: inside CharacterVisualController 0.1-0.26 ms/frame: phone owed |
| 42 | Low | skip: "measure first". R4: an event, not measured: "measure first" owed |
| 43 | Low | hot: CVC aims cleared on unbind, InkColors value slots (OK'd); flights / heldOverrides kept (removed on Land / Cancel; the local override must survive a respawn) |
| 44 | Low | skip: note only (no NaN source found; the camera guard #13 covers the visible case) |
| 45 | Low | fixed (MapAck plain table, pruned); AvatarKid (hot): skip, works today. R4: AvatarKid half closed, not a bug (the weak key lives while the template can be looked up; a strong table would leak) |
| 46 | Low | skip: frames vs seconds changes low-fps behaviour; note only. R4: listed for the user (low-fps look): count seconds behind a switch |
| 47 | Low | skip: note only (camera-parented rigs / effects work today; re-read 11-13: nothing replaces Workspace.CurrentCamera, only ViewportFrame cameras are set) |
| 48 | Low | skip: note only |
| 49 | Low | skip: needs a device (MobileController touch step on PC; the phone HUD fix is recent). R4 PC: MobileController 0.013 ms/frame: CLOSED (negligible) |
| 50 | Low | skip: hot file, only anchored (scripted) subjects after a hitch. R4: BUILT behind CameraController.RawFrameVelocity (default off = today), spec CameraHitchVelocity; recommend ON |
| 51 | Low | skip: needs the hot CameraController and a pad + mouse test. R4: BUILT behind CameraController.NoPadAssistOnMouse (default off = today), spec PadAssistMouse; recommend ON |
| 52 | Low | part: Flush added (#37); (11-13) a capture's mouse-button hold also ends on WindowFocusReleased (KeyBindsController, spec Audit/Gameplay/KeyCaptureFocus); per-key saves need the server's contract (audit-server) |
| 53 | Low | part: a failing step warns every 5 s; connecting only while showing / TextSize: not done (perf / look) |
| 54 | Low | skip: needs a device. R4 PC: only the first UIScale applies, which UiScaler is built around: the 0.8 / 1.2 phone check owed |
| 55 | Low | fixed (LoadingController pollPictures local) |
| 56 | Low | skip: note only (works today) |
| 57 | Low | skip: design (voice priority). R4: listed for the user (78 steals in the first minute) |
| 58 | Low | skip: needs the voice-priority rule (#57, design) and a listen (re-read 11-13: ChargerCharge allows 2 loops, so restarting a stolen loop would steal another charger's every 0.5 s Hold). R4: listed for the user (after #57: restart only when a voice is free) |
| 59 | Low | skip: perf. R4 PC: AudioController 0.011-0.024 ms/frame: CLOSED on PC; preload order on slow phones owed |
| 60 | Low | part: FXController updateLocal / updateRemote take at most 0.1 s; PlayerGui once: by design (Start must not yield); the Combatants watcher: works today (re-read 11-13: CharacterService makes the folder once per server) |
| 61 | Low | skip: perf / note only (re-read 11-13: nothing calls ProjectileRenderer:Cancel, so no step callback can overwrite Alive; the pools only matter after Stop). R4 PC: ProjectileRenderer 0.157 ms/frame; nothing calls Cancel: phone owed |
| 62 | Low | fixed in Modular (BombVisuals reads Keys.Instances.CombatantsFolder) |
| 63 | Low | skip: note only (polls -> signals refactor) |
| 64 | Low | skip: note only (the wait runs in its own thread, cancelled on the next combatant change) |
| 65 | Low | fixed in Modular (SplatGenerator's three 0.25 = PaintConfig.SmearBehindFactor) |
| 66 | Low | skip: depends on the server (note). R4: CLEARED, not a bug (verified both sides with audit-server) |
| 67 | Low | part: the pad cursor clamps dt (MapController); the other three: note only |
| 68 | Low | note for the server (nothing on the client) |
| 69 | Low | skip: note only |
| 70 | Low | skip: note only (style) |
| 71 | Low | skip: note only (long files) |

### shared (mine)
| # | sev | outcome |
|---|---|---|
| 1 | High | fixed (MapController pad cache) |
| 4 | Med | skip: decision (accept knowingly + an aim-statistics signal, or a per-life server secret): for the lead / audit-server. R4: listed (accept knowingly now; server aim-statistics signal later) |
| 5 | Med | done (Overnight decisions row 10: BalanceConfig.Apply kept, moved into Shared.Core.BalanceHook; a config that cannot find BalanceConfig warns once in Studio) |
| 10 | Med | fixed (LoadingScreen.V2 roster settles on a Roster timeout / live match) |
| 11 | Med | skip: unverified (needs a cross-device determinism check; rounding changes splat edges on both sides). R4: the phone vs server check owed (one PC cannot differ) |
| 12 | Med | fixed (PaintTransport warns once) |
| 13 | Med | fixed (MapQuery cache) |
| 14 | Med | fixed (BaseFields re-reads on a late forcefield part) |
| 15 | Med | fixed (MapPaint reads PaintFaces like SurfaceMapping) |
| 16 | Low | for audit-server (the gate needs the server's arrival clock in BombService) |
| 18 | Low | fixed (Net warns on an unvalidated handled message; MissingValidators() for a start check: audit-server may call it) |
| 19 | Low | fixed (Net warns when the admission filter fails; still fail open) |
| 20 | Low | skip: note only (a type rename) |
| 21 | Low | skip: note only |
| 22 | Low | skip: needs a map check (grate stacks); a gameplay change on both sides. R4: CLEARED: no grates or rails on any of the 6 maps |
| 23 | Low | fixed (ArchetypeRegistry.Exists); audit-server switches WeaponService / GunGameMode to it |
| 24 | Low | skip: hot Recoil + per-shot only (perf). R4: BUILT (pcall the method, no closure per shot) |
| 25 | Low | fixed in Modular (Shooter's fire loop and round spawns on Common.AutoFire / Common.Rounds) |
| 26 | Low | skip: note only (no player sees the client's coverage) |
| 27 | Low | skip: note only ("when next touched") |
| 28 | Low | skip: needs a profile. R4: not isolable on PC (LuaHeap 74 -> 91 MB in 40 s, all systems): phone profile owed |
| 29 | Low | fixed in Modular (ActiveMap from Keys, one TurfGrid.Reach formula, MapConventions reads PaintConfig) |
| 30 | Low | skip: note only (no NaN source; clamping |Move| would change bot side-swim) |
| 31 | Low | skip: needs a profile. R4: CLEARED: no rails on any map |
| 32 | Low | for audit-server (DataService BindToClose) |
| 33 | Low | for audit-server (MatchmakingService code) |
| 34 | Low | skip: the team reads live Info lines (FLog::CreatorOutput: the boot line, the map mode line the audit itself used). R4: BUILT behind Log.LiveLevel (unset = Info = today); recommend Warn at launch |
| 35 | Low | skip: note only (theoretical) |
| 37 | Low | for the lead (moving modules out of ReplicatedStorage is a restructure / removal) |
| 39 | Low | skip: the user's text (Update List build's file). R4: BUILT (frozen); the sample text is the user's -> part |
| 41 | Low | skip: the user's job (upload own copies). R4: listed (the user uploads own copies) |
| 42 | Low | skip: needs a writer check on both sides (QuestCatalog, MapPictures); RecoilConfig / ViewFeelConfig are hot |
| 44 | Low | skip: creator's choice. R4: listed (the creator's pick stays; recommend 3-5 s) |
| 45 | Low | skip: note only ("when next touched") |
| 46 | Low | fixed in Modular (admin attribute names from Keys, one Form type, UpdateLogModel's max from SettingsConfig) |
| 47 | Low | done in Modular (Types.Keys CanPickR15 for audit-server; LoadingScreen.V2's two dev ids stay: display content, no privilege) |

## How to roll back

`rollback.lua` (generated by `tools/make_rollback.py` from `tools/rollback_plan.tsv`: 35 edits in 33 scripts, Highs first
in push order) undoes every edit by swapping its hunks back, newest edit first, after checking that every script is
still at its recorded after-checksum (all or none: a script changed since refuses the whole rollback; redo by hand from
`before/` then). With `REMOVE_SPECS = true` it also removes `ServerStorage.Tests.Audit.Gameplay` (those 7 specs pin the
fixes and would fail). Paste it into execute_luau (Edit). `tools/test_rollback.py rollback.lua tools/rollback_plan.tsv`
replays it offline as Lua reads it: every edit forward from `before/` (via `after/high/` for the two scripts edited
twice), then the rollback from `after/`, ending byte-identical to every `before/` copy: passes (22:1xZ).
`tools/rollback_plan_highs.tsv` is the Highs-only plan (for a partial rollback: regenerate with
`make_rollback.py tools/rollback_plan_highs.tsv <out>`; it refuses while the later edits of MatchTripController and
MapController are live).

Dead specs: `deadspecs/rollback_deadspecs.lua` (1 edit, MapHint.spec; no other rollback touches that spec, so it can
run in any order).

Round 4: `round4/rollback_round4.lua` (11 scripts, newest first, all or none; tested by dry run). Run it FIRST, before
every other rollback below.

Skips re-read: `skips/rollback_skips.lua` (1 edit, KeyBindsController 426793604 -> 1067045808). Run it BEFORE
`rollback.lua`, whose gate expects KeyBindsController at 1067045808. With `REMOVE_SPEC = true` it also removes
`Audit/Gameplay/KeyCaptureFocus.spec`, which pins the fix and would fail.

Order with peers: weapon inspect's `reference/weapon_inspect/build/third/rollback_r2.lua` gates on the hot befores
(CameraController 1896546650, WeaponController 4123847596): run mine FIRST. Keep `before/` and `rollback.lua`
byte-for-byte until the batch is signed off (weapon inspect's gates depend on them).

## For the lead to remove

(none)

## Needs the user

- Round 4 switches, all OFF (today's behaviour) until you turn them on (attributes in Studio's Properties):
  `CameraController.RawFrameVelocity = true` (cg#50, recommended: no camera jump after a hitch during a scripted
  flight), `CameraController.NoPadAssistOnMouse = true` (cg#51, recommended: no pad aim assist on frames the mouse
  moved), `Shared.Utilities.Log.LiveLevel = "Warn"` (shared#34, recommended at launch).
- Round 4 for you: replace the Update List's ten sample cards (one promises a 3-second shield; PlayerConfig says 1.6);
  upload your own copies of the three ShotVfxConfig textures (shared#41); decide the loading screen's 10 s minimum
  (shared#44; recommended 3-5 s for returning players); the listed look / feel picks cg#8, #21, #46, #57, #58 and
  shared#4 (CHANGES "Round 4").
- Round 4 phone half (with the PC numbers in "Round 4"): cg#9, #10, #14, #15, #17, #18, #22, #23, #26, #27, #29, #30,
  #33, #41, #42, #54, #59, #61; shared#11, #28.
- Live / device checks not done (no playtests from audit sessions): the LOBBY / L retry after a failed trip back (cg#1)
  and MatchLoadedIn on a slow arrival (cg#12) need a real match server; phone checks: TurfRaster / PaintRenderer cost
  (cg#2, #3), the 44 px pin hit area (cg#32), MaxBanks 6 on Low (cg#25); F6 for a non-admin in a live server (cg#35).
