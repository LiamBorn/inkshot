# gs-specs: the Gamemode Selector specs (2026-11-13)

**Summary (kept current at the top):** the four specs are LIVE in `ServerStorage.Tests.Lobby` (Archivable) and GREEN after
the lead's swap (23:15Z: `UI.GamemodesScreen` = the selector, today's gui parked as `Drafts.GamemodesScreen_Minimal`):
`TESTS PASSED: 243 passed, 0 failed, 0 skipped` (23:23Z; Filter "Gamemode" over `Roots = { Tests.Lobby }`):
GamemodeSelectorMotion 119, GamemodeSelector 35, GamemodeSelectorFlow 14, GamemodeSelectorLayout 20, GamemodesScreen 25,
GamemodesMinimal 24 (+ 6 Lobby cases whose names say "Gamemode"). They run against GamemodesMotion (18682 / 1228300478),
GamemodesLayout v4 (10633 / 2143697804), GamemodesSelector (79045 / 1049392008), the dispatcher (GamemodesController 47807 /
3192859517), LobbyFlow D22 (19401 / 1317661359) and the swapped template (FoundChip 126 since 23:2xZ). SWAP_IMPACT.md's two
old specs pass after the swap (25 / 24). Nothing of anyone else's was edited; nothing of mine is left in Studio but the
four specs.

Rules: `../CONTRACT.md` (§3 Studio, §4 template, §5 the lead's modules, §6 the binder). Checksum = `(h * 31 + byte) mod
2^32` over every byte of `.Source`.

## The specs (`ServerStorage.Tests.Lobby`, Archivable; local exact copies in `code/`)

| Spec | What it pins | Depends on | Skips when |
|---|---|---|---|
| `GamemodeSelectorMotion.spec` | `GamemodesMotion.T` against every PLAN §5 / §5a / §5b row (M1a–M11, E1–E9, the Selected pop; the preview wins where the prose differs: `Close.FlyFade` +0.25, `Close.Total` 0.32), the pace rule (controls ≤ 0.30 s), the open ends at 0.62 s, closes by `Total` / `FlyTotal`; `ease` endpoints and shapes vs TweenService's own curves, "Back" = the kit's outBack (1.2), "RobloxBack" = TweenService's Back (1.70158); `info`; the value clock (delays, the preview kit's queue rules, the press trace, timers, cancel / clear, the Selected pop overshoot) | GamemodesMotion (live 21:38Z) | the module is missing |
| `GamemodeSelectorLayout.spec` | `GamemodesLayout`: CONTRACT §4 board constants (v2 = the Figma frame's own geometry: cards top 454, squares 100 px 8 apart from y 854, header lines 2 px, stars 814 / 1107), the centred party row, `detect` (Force, TenFoot, touch phone / tablet at 500 pt), `fit` for PC 1920×1080 / 2560×1080 / 1024×768, TV 1920×1080 (×1.008 about the screen centre), tablet 1024×768 (×1.4257, centred), phone 844×390 (the lead's safe-area margins; PLAN's pt sizes), the UI Scale setting, the smallest phone, `toScreen` (= the preview's `GS.toCanvas`), `backdrop` | GamemodesLayout v2 (local 9990 / 308100178; live is v1 until the lead's next window) | the module is missing |
| `GamemodeSelectorFlow.spec` | the names the swap keeps (Keys, LobbyFlow, the controller, MatchmakingController.HideUnder, InputRouting Back); ScreenPolicy (Menu, 45, Pop, OpenWipe) and D21 (no `Minimal` child); LobbyFlow D22 (`PartyOverGamemodes`: stack, Back, the rollback); the dispatcher (Version → GamemodesSelector, the parked Minimal gui → GamemodesMinimal) and, through the real controller, G4 / G5 (HandleBack's fly-in close: one Back) / M6c | LobbyFlow D22 (live 21:41Z), the dispatcher hunk (live 22:04Z), GamemodesSelector (gs-binder), the template (gs-import) | each part skips with its reason until its pieces are live |
| `GamemodeSelector.spec` | the template (CONTRACT §4: gui settings incl. `ClipToDeviceSafeArea` off, the switches, every name and class, cards' ModeId / QueueId / InkColor / Order, geometry ±2 board px, rest states, the purple backdrop, PartyRow's needs (one Party, X-Scale pitch = 108 px), the X, anchors, text ≥ 13 px) and the binder on a clone with fake actions (press → Queue 0.12 s later, cancel, switch, M11 bubble, SEARCHING m:ss + ring, MATCH FOUND!, the Selected look on hover / focus, no ink on hover, the left-end splat, G7, keys, devices, the X / backdrop / tap, HandleBack, Matchmaking off, copy, nothing moves at rest, Destroy). Every mismatch of a test is listed together (first 30) | the template, then the binder | no template; then (binder part) no binder |

## Decisions and numbers (agreed with the lead / gs-binder, 2026-11-13)

- TV / PC content scales about the SCREEN centre (the preview's `GS.layout`): Console 1920×1080 = Content 1.008,
  ContentCenter (960, 686.664). The lead changed GamemodesLayout to it (~21:55Z) after my note.
- Phone: `Layout.fit` takes the safe area in pt with the lead's margins (70 pt ✕ row, 8 pt edges): 844×390 → Content
  1.61194, Total 0.58209 (titles 17.2 pt, CTF 21.2, header 14.1, cards 229 × 122). `GS.layout` taken literally (its
  61 / 70 / 27 are canvas px at 1.3 px per pt) would give 1.514. Pinned: the lead's.
- Motion: where PLAN §5's prose and the preview differ, the preview wins (Close.FlyFade +0.25 s, Close.Total 0.32 s).
- Figma's own geometry (gs-import, 22:1xZ; Layout v2 / v3) replaces the screenshot's: cards top 454; squares 100 px, 8
  apart, y 854..954, centres 906 / 1014, Selected 120, Headshot 92 centred at (50, 48); header lines 2 px at ~429
  (x 354..793 / 1128..1566); stars 22 × 24 at (814.1, 430) / (1107, 430); header label (960.3, 429.8); titles at card y
  71 / 78.5, subtitles 107.5; Roblox TextSizes (= 1.21 × em): titles 45.3 / 36.8, subtitles 17.8, header 25.4, chips 16.
  Phone squares are therefore 58 pt (PLAN said 56 for 96 px squares).
- The binder seams the spec uses (gs-binder, 22:1xZ): `SetParty(members, myUserId)`; M11 by swapping
  `PartyController.LeaderStartsMatch` for the test (restored after each); `Inspect().Bubbles`; `HandleBack()`;
  `Press("Backdrop", "Touch")` = a tap (returns false, no close; added by gs-binder on request).
- PartyRow needs (told gs-import): the FIRST descendant named Party; Me / InviteBtn placed by X Scale (pitch = X Scale
  difference); else member heads stack.

## Checksums (also `../CHECKSUMS.tsv` once pushed)

| Local file | bytes / checksum |
|---|---|
| `code/GamemodeSelectorMotion.spec.lua` | 29079 / 1751314664 (live, = local) |
| `code/GamemodeSelectorLayout.spec.lua` | 23815 / 4122209245 (live, = local; v3/v4 numbers, float32 tolerances) |
| `code/GamemodeSelectorFlow.spec.lua` | 20615 / 544260919 (live, = local) |
| `code/GamemodeSelector.spec.lua` | 56498 / 3456790366 (live, = local; v3 centres, TextSizes ±1, env seam, backdrop modes, FoundChip 126) |

`../CHECKSUMS.tsv` has the nine push lines (four new at 22:49Z, two tolerance fixes at 22:50Z, the backdrop test 23:13Z,
the FoundChip / CHIP.Found 126 pair 23:23Z).

Staged in Studio (22:3x–22:4xZ, no lock: tiny non-Archivable StringValues in `ServerStorage.GS_SpecsStage`, typed in, then
the v3 edits applied there as exact replacements): Motion, Layout, Flow, Selector1 + Selector2, each equal to the local
file by checksum and compiling. The install (one short call under the lock) creates the four `.spec` ModuleScripts from
them; the stage folder is removed after.

## Runs (Studio 46e3ce5c, under `.studio_lock`, 22:49:01-22:51:17Z)

1. 22:49Z, first run: 182 passed, 5 failed, 0 skipped (2.8 s). All five were the specs' own tolerances, no code fault:
   - GamemodeSelector "places each card's look ...": TDM / FFA `Title.TextSize = 36` (Figma 36.8), subtitles `17` (17.8):
     Roblox keeps TextSize whole (36.8 is stored as 36). Spec tolerance ±0.6 -> ±1 (CTF 45, header 25, chips 16 passed).
   - GamemodeSelectorLayout tablet / phone / UI Scale / smallest phone: `921.5999870300293` vs 921.6, `69.99999237` vs
     70, `(232.800003, 392.999969)` vs (232.8, 393): Vector2 holds float32. Every screen / board px check -> 1e-3 (50
     tolerances: 43 x 1e-6, 7 x 1e-4).
2. 22:50Z, after both fixes (applied in Studio as exact replacements, checksums equal to the local files): **187 passed, 0
   failed, 0 skipped** (2.2 s).
3. 23:13Z (lock 23:12:59-23:13:34Z), after gs-binder's Purple white-base fix and party patch (binder 79045 / 1049392008)
   and gs-import's whole TextSizes: one new test in GamemodeSelector.spec, "paints the backdrop per switch (D1)": a bound
   clone in Purple = white base + gradient + Fill (glow, corner splats) at transparency 0; Figma = #251A4B at
   transparency 1, the FigmaBackdrop picture, no gradient; Dim = black at 0.2. **188 passed, 0 failed, 0 skipped** (1.7 s).
4. 23:23Z (lock 23:22:47-23:23:43Z), AFTER THE SWAP and the lead's Layout v4 (CHIP.Found 126; gs-import widened FoundChip
   to 126 for the lead's padding ask): GamemodeSelector.spec FoundChip 116 -> 126 and GamemodeSelectorLayout.spec
   CHIP.Found 116 -> 126 (the lead's post-swap run had 236 / 1: that one stale expectation). Filter "Gamemode" (mine + the
   two old Gamemodes specs): **243 passed, 0 failed, 0 skipped** (6.0 s); Flow's rollback bind ran on the parked
   `Drafts.GamemodesScreen_Minimal`.

Everything the binder half drives goes through `Step(dt, serverNow)` only (no waits); the run takes ~2 s.
The run used `RunDetailed({ Filter = "GamemodeSelector", Roots = { ServerStorage.Tests.Lobby } })` (only the Lobby specs
are loaded: lighter on this Studio than the whole tree; the same cases as the CONTRACT's "Lobby/GamemodeSelector" filter).

## Open / owed

- (Done 23:23Z: the post-swap run, mine + the two old Gamemodes specs, 243 / 0 / 0.) The lead's full suite and playtest
  remain the lead's.
- (Done 23:10Z by gs-import: whole TextSizes 45 / 37 / 18 / 25 / 16, the nearest to Figma's 45.3 / 36.8 / 17.8 / 25.4 / 16.)
- Not checkable in Edit: the real touch path (UserInputService) of "a tap on the backdrop does nothing" (the spec uses the
  binder's `Press("Backdrop", "Touch")` seam); anything drawn (the lead's playtest).
