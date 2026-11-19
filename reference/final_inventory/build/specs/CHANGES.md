# FinalInventory build: inv-specs record

2026-11-04. Session **inv-specs** under `../CONTRACT.md` (lead "Inventory detailed plan with animations"). Studio
`5ba61b59-c4fe-4c66-8797-77c63de7e1a1` (WIP, since the 2026-11-05 03:41Z restart; earlier runs on f675547e-…, b278d768-…). Checksums are `(h*31+byte) mod 2^32` over the exact bytes.
Every Studio write held `../.push_lock`; filtered spec runs only (never the full suite, never a playtest).

## 1. `InventoryController.InventoryModel`: the Final section (CONTRACT §4.6)

| | bytes | checksum | local copy |
|---|---|---|---|
| before | 43775 | 86426369 | `before/InventoryModel.lua` (= `reference/mobile_gameplay/live/.../InventoryModel.lua`) |
| after | 53694 | 2867579509 | `after/InventoryModel.lua` |
| the section alone | 9919 | | `final_section.lua` |

How: cloned the live module to `ServerStorage.InvStage.Specs_InventoryModel`, applied the one `multi_edit` there,
checked length + checksum + `loadstring` + a FreshRequire smoke (the plan's seven cards: colours, subtitles, Desc lines,
amounts, xN, icons; Koi's odds rows), then the same `multi_edit` on the live module (old string
`return table.freeze(InventoryModel)`, the only occurrence; the section goes right above it, nothing above changes),
re-checked (53694 / 2867579509, compiles, same as the stage) and destroyed the stage.

API as built (item = an `items()` Item, a ConsumableDef or an id string):
- `FinalColors[Grey|Green|Blue|Purple|Orange] = { Face, Plate }`, `FinalCardColor[id]` (D4), `FinalTierOrder`,
  `FinalTierColor[tier]` (D20), `FinalCrateSubtitle`.
- `finalColor(item) -> { Name, Face, Plate }` (unknown crates Grey, unknown consumables Blue).
- `finalSubtitle(item)`, `finalDesc(item) -> { line1, line2 }` (`{ "", "" }` for a crate).
- `finalAmounts(item, have?, opts?)`: crates AND boosts use the crate rule (= `useCounts(nil, n)`: x1, x5 once you own
  5, your max up to 10 last); Quest Reroll `{ 1 }`; 0 owned `{}`; `have` defaults to `item.Count`. Optional
  `opts = { Boosts, Now }`: a boost's amounts stop at the uses that still add time before its 10 h cap, `{}` once maxed
  (ConsumableCore refuses "Capped"). Judgement calls, told to the lead: boosts get x1 x5 max (the plan's popup video:
  5 Coin Boosts -> x1 x5), not today's consumable `{ 1 }`; the cap option is new.
- `finalTiers(crateId, owned?) -> { Tier, Label, Color, Plate, ColorName, Skins, Owned, Chance, Text, SkinsText, Fill }`,
  best first (5 rows for every crate today; Fill = Chance / the commonest tier).
- `finalCountText(n) -> "x12"`, `finalIcon(item)` (CrateIcons for crates, else the item's Icon).

## 2. Specs

| Spec (`ServerStorage.Tests.Inventory.`) | bytes | checksum | local copy |
|---|---|---|---|
| `InventoryModelFinal.spec` | 14429 | 3090528700 | `InventoryModelFinal.spec.lua` |
| `InventoryMotionFinal.spec` | 19623 | 351908308 | `InventoryMotionFinal.spec.lua` |
| `InventoryFinal.spec` | **39384** | **3101546628** (v8, 2026-11-05 04:12Z; v1 was 33370 / 2392896766) | `InventoryFinal.spec.lua` (skips itself without the binder + a template / stand-in) |
| `InventoryLayout.spec` (inv-layout's, taken over 2026-11-05 when inv-layout was archived) | 42592 | 250583395 | `../layout/InventoryLayout.spec.lua` |
| `InventoryPad.spec` (inv-layout's, taken over 2026-11-05) | 18653 | 1797341039 | `../layout/InventoryPad.spec.lua` |

The two layout specs went in 2026-11-05 03:46–03:50Z: staged as `ServerStorage.InvStage.spec_IL_1` (21309 / 2865896930),
`spec_IL_2` (21283 / 671240837) and `spec_IP_1` (18653 / 1797341039) by `multi_edit`, joined + checked + compiled, created
under plain names (`UpdateSourceAsync`), checked again, renamed to `.spec`; the stage chunks were removed afterwards.

`InventoryMotion.spec` already existed (it pins the old `InventoryController.Motion`), so the new one is
`InventoryMotionFinal.spec`. Its first push (19593 / 4148844251) had a 1e-9 tolerance on TweenInfo's float32 Time;
fixed to 1e-6 the same way (rename to a plain name, one `multi_edit`, rename back).

## 3. Runs

| When (UTC) | Filter | Result |
|---|---|---|
| 22:00:51 | `Inventory/InventoryModel` | 41 passed, 0 failed (the old 24 + 17) |
| 22:01:19 | `Inventory/InventoryModelFinal` | 17 passed, 0 failed |
| ~22:08 | `Inventory/InventoryMotionFinal` (first push) | 22 passed, 2 failed: `Return.OwnedPop.Peak = 1.08, want 1.12` (the lead's module) + my float32 tolerance |
| ~22:11 | `Inventory/InventoryMotionFinal` | 23 passed, 1 failed: `Return.OwnedPop.Peak = 1.08, want 1.12`, sent to the lead |
| 22:20:27 | `Inventory/InventoryMotionFinal` (the lead's fix: InventoryMotion 17016 / 3793594840) | 24 passed, 0 failed |
| ~22:50 | `Inventory/InventoryScreenV2` (retargeted, before the swap) | 14 passed, 0 failed |
| ~22:50 | `Inventory/InventoryFinal` (no binder in Studio yet) | 0 passed, 0 failed, 1 skipped |
| 2026-11-05 03:50:43 | `Inventory/InventoryLayout >` (first run ever; IC.InventoryLayout 23527 / 2144883957) | **34 passed, 0 failed** (2689 ms) |
| 2026-11-05 03:50:43 | `Inventory/InventoryPad >` (first run ever; IC.InventoryPad 27966 / 2683230419, IC.InventoryMotion 17016 / 3793594840) | **21 passed, 0 failed** (2504 ms) |
| 03:57:27 | `Inventory/InventoryFinal >` v3 (34103 / 2976300079), stand-in / real template (`Drafts.InventoryScreen_Final`) | 18 passed, 3 failed, 1 skipped / 19 passed, 3 failed, 0 skipped: the same 3 spec-side checks (below) |
| 03:59:23 | the same, v4 (34961 / 2655639348) | 20 / 1 / 1 and 21 / 1 / 0: `PC: mode Wide` (a parked gui measures Studio's viewport, below) |
| **04:01:29** | **the same, v5 (35409 / 1851882850)** | **stand-in 21 passed, 0 failed, 1 skipped (the template check, by design; 11.7 s); real template 22 passed, 0 failed (19.1 s)**, Wide 2520 x 1080 and Phone 844 x 390 through `SetViewport` included |
| 04:09:52 | `InventoryFinal > <each describe>` with `Roots = { Tests.Inventory }` (one run per group, 0.3 s apart), v7 (38736 / 3128449095) on binder **128923 / 2768214886** | stand-in 21 / 1 / 1, real template 22 / 1 / 0: my USE x5 chain's end (a running boost keeps its card, below) |
| **04:12:43** | **the same, v8 (39384 / 3101546628), binder 128923 / 2768214886** | **stand-in 22 passed, 0 failed, 1 skipped (10.0 s in all, longest group 2.4 s); real template 23 passed, 0 failed (7.7 s in all, longest group 2.2 s)** |

## 4. Findings sent

- Lead: `InventoryMotion.T.Return.OwnedPop.Peak` 1.08 -> 1.12 (the preview's `pop.cntN` has `popK: 0.12`,
  `popIt(200)`); the `CloseScreen.AllAfter` comment counts from the last card's start, the preview from `Stagger x n`.

## 5. Swap fallout (step 4): which existing specs the swap breaks

Searched `ServerStorage.Tests` for `InventoryScreen`, `designOf`, `InventoryScreenMin`, `InventoryScreenV2`, `Minimal`,
`showsMinimal`, and every spec that walks the live UI templates. After the swap the live `UI.InventoryScreen` carries
`Look = "Final"` and a hidden `Final` frame, and the dispatcher binds Final before Min / V2.

| Spec | Breaks? | Why / what |
|---|---|---|
| `Inventory/InventoryScreenV2` | **yes** | `template()` = the live screen (Version "InventoryV2"); its `rig()` and its dispatcher test clone it and remove only `Minimal`, so the clone would bind **Final** (dry-checked in Studio on a throw-away clone: untouched -> Final, old rig -> Final, new rig -> V2). Retargeted: the clone also drops `Look` and `Final` (2 exact-string edits, `retargets/InventoryScreenV2.edits.json`). Passes before (14 / 0) and after (dry check) |
| `Inventory/InventoryScreenMin` | no | builds its own ScreenGui with only a clone of `live.Minimal` (no Look, no Final) |
| `Inventory/InventoryScreen` (V1) | no | the parked `Drafts.InventoryScreen_Temp` / a Design "InventoryTemp" screen |
| `Inventory/InventoryController`, `Inventory/CrateHandoff` | no | fake worlds and binders (no StarterGui, no dispatcher) |
| `UIKit/UiScreens` | no, if the Final frame is fully Archivable | "clone script-free and complete": `#clone:GetDescendants() == #template:GetDescendants() - scripts` (InventoryFinal.spec's template check asserts Archivable everywhere) |
| `UIKit/Contracts`, `UIKit/OpenWipe`, `Lobby/LobbyFlow`, `Lobby/LobbyCamera` | no | names / policies only (25 screens, OpenWipe = true for InventoryScreen, `Inventory -> InventoryScreen`) |
| V2's "never leaves anything in the template, every anchor 0.5" | no, if the importer keeps every anchor at 0.5 (CONTRACT §3) | it walks the whole live screen, so after the swap it also covers the Final frame |

`retargets/InventoryScreenV2.spec` copies: `before/` 15748 / 1414113534, `after/` 16153 / 2265214278 (pushed 22:48Z,
rename -> one multi_edit -> verify -> rename back; it compiles).

After the swap (2026-11-05, the lead: live `UI.InventoryScreen` with Look = "Final"), the lead's "Inventory" filter ran
347 passed, 0 failed, 0 skipped (with InventoryFinal.spec v5), the retargeted InventoryScreenV2 included.

## 6. The real template, checked by hand (2026-11-04 ~23:42Z, read-only)

`StarterGui.UI.Drafts.InventoryScreen_Final.Final` (inv-import): 131 GuiObjects, all anchored 0.5, 0.5, all Archivable,
every ImageLabel has a picture, no runtime attribute, Version "InventoryFinal", DesignWidth 1920, DesignHeight 1080,
Figma "1606:1144 FInalInventory", Final / Templates / Popup hidden at rest. Of my 52 §3 paths, two were not found:
- `Board.Popup.BorderSplat` (the green border splat, §3 / PLAN §5d) is absent ON PURPOSE (lead, 2026-11-04: the user's
  Figma frame no longer has that splat, 1637:51; the import follows the frame). I had asked inv-import to add it and
  retracted that. The spec now checks it only if present (then it must be its own ImageLabel).
- `Board.Popup.List.Row1.Fill` was my mistake: §3 puts it under `Track` (`Row1.Track.Fill`, present). Fixed locally.

## 7. InventoryFinal.spec v2 -> v5 (pushed 2026-11-05 03:56-04:00Z; stand-in IC.InventoryFinalStandIn 14132 / 1969384313)

**Correction (04:13Z):** I first wrote these runs were on binder 128449 / 2709789608 (what Studio had at my 03:54Z
check). inv-binder patched it while they ran (binder/CHANGES.md push log: 128659 at 03:54Z, 128674 at 03:57Z with the
`_popOwned` name-clash fix, 128923 at 04:00Z with the mouse / pad-focus fix), and I did not read the checksum at each
run, so which binder each 03:57-04:01 run hit is not known. From 04:09Z every run reads the binder first (§8).

v2 (33795 / 921414163, the local changes listed under "v2" below) was staged as `InvStage.spec_IF_1` / `spec_IF_2`, joined,
checked, compiled and written over v1 with `UpdateSourceAsync`; the later fixes went in as checked exact-string patches
through `execute_luau` (old text -> new text, the result's length + checksum = the local file, then `UpdateSourceAsync`).
- v3 (34103 / 2976300079): `source()` honours `ServerStorage.DevTools`' attribute `InventoryFinalSource` = "StandIn" or
  "Draft" for a run (the draft is found first otherwise), so one spec runs on the stand-in and on the real template.
- v4 (34961 / 2655639348), spec-side: the two "a hover adds no ink" checks compared the live `Inspect().Ink.Count`, which
  drops as the entrance's / open's ink fades (4 -> 0, 6 -> 5 while hovering): they now let that ink fade first, then a
  hover must add none. The console check read `Inspect().BoardScale`, which is the motion's share (`_boardS.V`, 1 at
  rest); the title-safe x0.92 rides `Board.Size` (= geo.BoardScale x that share), so every device case now checks the
  Board's Size.
- v5 (35409 / 1851882850), spec-side: a ScreenGui parked in ServerStorage still measures Studio's viewport in Edit
  (1249 x 640 here, which InventoryLayout calls Wide for a mouse; probed 04:00Z), so `rig()` pins
  `SetViewport(1920 x 1080)` + `SetDevice("Mouse")` and each device case sets its own viewport (PC / Console 1920 x 1080,
  Tablet 1024 x 768, Wide 2520 x 1080, Phone 844 x 390).
No binder change was needed. FYI sent to inv-binder: the parked-gui size (its comment says such a gui has no size) and
`Inspect().BoardScale`'s meaning.

### v2 (the local changes before the push, written while Studio was paused ~00:05Z: the Mac ran out of memory)

- the Fill path above;
- a `ready()` helper (SetState, PlayEntrance, 1 s of steps) at the start of the on-screen flows: before an entrance the
  binder applies a state "at rest" (no M12), so the pop-in / roll checks need the screen entered as the controller does.
- the binder's hooks as built (inv-binder's local copy, 126192 bytes): `SetViewport(size?)` exists, so the Wide / Phone
  cases run; `InventoryFinalStandIn.build(opts?)` returns a ScreenGui with `Final` (the spec takes its Final frame).
- BorderSplat optional (above).
v2 was 33795 / 921414163 (Studio then had v1, 33370 / 2392896766).

## 8. InventoryFinal.spec v6 -> v8 (2026-11-05 04:09-04:12Z, binder 128923 / 2768214886, asked by the lead)

- v6/v7 (38736 / 3128449095), the lead's two asks:
  - **Selection follows the device** (the lead's Edit-preview find: with a mouse the pop-up opened with x1 selected; the
    pad tracked focus while disabled). New `it` under devices: mouse click opens -> no amount Selected; hover x5 -> only
    x5; close -> no card Selected / hovered / lifted (`Cards[i].Scale > 1.005` counts as lifted); OpenCard on a mouse ->
    nothing selected; gamepad (`SetDevice("Gamepad")`) open -> x1 Selected; `SetDevice("Mouse")` while open -> nothing.
  - **M10's timings and the real USE chain** (the bug 128449 had: `self._popOwned = capture(...)` shadowed
    `Binder._popOwned`; the error inside a scheduled moment was swallowed by Step's pcall). The return test now checks
    the first frame shows the screen as it went (x7, x1 x5 x7, 143,879), +0.3 s Owned x2 and x1 x2 (and the card x2),
    +1.3 s 146,379. The USE x5 chain now sends each answer with its profile update (one boost fewer, 30 min more), as
    the game does, and checks the 4th and 5th Use each come >= 1.05 s after the one before. The old return test checked
    only at +1.45 s and the old chain sent no profile updates, which is why they could pass on 128449.
- v8 (39384 / 3101546628), spec-side: after the last Coin Boost its boost runs (150 min), and PLAN D2 keeps "consumables
  with a count or a running boost" (the model: `if n > 0 or running`), so its card stays at x0 with no amounts; the chain
  test now expects that (a probe at 04:11Z: pop-up open at x0, no amounts, notice "2× Coin Boost on: +150 min", the
  card listed, 6 s later too, either answer order). The stack running out (D12, M11) is checked on the last Quest
  Reroll instead (no boost keeps it): the pop-up shuts and the card leaves, 6 cards left.
- Runs now go one describe per `RunDetailed` (`Filter = "InventoryFinal > <describe>"`, `Roots = { Tests.Inventory }`,
  0.3 s apart in a deferred thread), so Studio (shared with the Missions build) is never held more than ~2.5 s at once.
- Not done: the new checks were not run against 128449 itself (it is gone from Studio); that they would have failed
  there rests on the bug as inv-binder and the lead describe it (the +0.25 s roll is the call that errored).

## 9. Hand-off (2026-11-05 ~04:15Z)

- Pushed and in Studio (all = the local copies here): the model's Final section (`after/InventoryModel.lua` 53694 /
  2867579509), `InventoryModelFinal.spec` 14429 / 3090528700, `InventoryMotionFinal.spec` 19623 / 351908308,
  `InventoryFinal.spec` v8 39384 / 3101546628, the `InventoryScreenV2.spec` retarget 16153 / 2265214278, and
  inv-layout's `InventoryLayout.spec` 42592 / 250583395 + `InventoryPad.spec` 18653 / 1797341039.
- Last runs: InventoryFinal v8 on binder 128923 / 2768214886: real template 23 / 0, stand-in 22 / 0 / 1 (by design);
  InventoryLayout 34 / 0; InventoryPad 21 / 0; the lead's post-swap "Inventory" filter 347 / 0 / 0 (with v5). The lead
  re-runs the Inventory filter with v8; nothing is owed from inv-specs.
- Not delivered: my last note to inv-binder (archived first) that its `binder/CHANGES.md` "Checks" line still lists my
  earlier 21 / 0 and 22 / 0; the current numbers are those above.
- Studio left clean: no `InvStage.spec_*` chunks, no `ServerStorage.InventoryFinalSpec` / `InvSpecsDiag`, no
  `InvSpecsRun*` / `InventoryFinalSource` attributes on `ServerStorage.DevTools`.

## Lead note (2026-11-05 ~11:55Z): spec v10
`Tests.Inventory.InventoryFinal.spec` is now **42203 / 3025792745** (v8 39384 / 3101546628 → v9 41516 / 600367699 → v10).
It adds two cases:
- "HandleBack (B / Backspace)": the pop-up first, then M13 bottom-first, Back called once, false when not shown;
- "a pop-up's row is Visible on the frame it opens": a spy on the pad's `Focus` records hidden pop-up buttons. It
  failed on the attempt-1 binder with "Open1", which is how the live bug was reproduced in Edit.

Inventory filter: 350 / 0. Local copy: `InventoryFinal.spec.lua` (= `../lead/fix_1105/InventoryFinal.spec_v10.lua`).
