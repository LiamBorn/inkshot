# GameplayNew input wiring: CHANGES (2026-10-14)

**Task:** the input piece of the GameplayNew HUD build (plan: `reference/gameplay_new/PLAN.md`, decisions D6 and D13–D15, all ★).
- The coordinator session owns the HUD (GameplayScreen / MatchHud) and the swap.
- Sibling sessions own Emote, Slide and Quick Melee.

**Status**
- **Live in WIP (Edit mode, place 116196356143708):** all 18 scripts listed below were pushed with multi_edit exact-string hunks, and each one's checksum was verified afterwards.
- **No playtest was run.** The live checks owed are at the end.

**Folder:**
- `before/`, `after/`: exact copies, with `CHECKSUMS.tsv` ((h·31+byte) mod 2³²).
- `hunks/`: the exact multi_edit hunks as pushed.
- `tools/`:
  - `make_hunks.py`: before/after → hunks, self-checked;
  - `checksum.py`;
  - `geometry_check.py`: offline touch maths;
  - `receive.py`;
  - `patch_*.py`.

## What changed

| Script (WIP) | Change |
|---|---|
| `ReplicatedStorage.Shared.Config.InputConfig` | New actions `Emote` (B / pad d-pad down with `LongPress = 0.3`), `Slide` (C / LB) and `Melee` (F / R3). Context keys `Emote` / `Slide` / `Melee`: on in Gameplay, off on the held map, in menus and when Disabled. The Special is `{ Four, Q }` / `{ ButtonY }` with `KeyGroups = { [Four] = "Slot" }`. SlotPrevious has no pad button (wheel only). New fields `KeyGroups`, `LongPress`. Export `GameplayNew` (from the module's `GameplayNewInput` attribute). |
| `…InputController.InputBindings` | Load-time conflict check per input group: a KeyGroups key is checked against its gate. A LongPress action may share a pad button with one plain action in the same context. `ActionInfo.LongPress`; `InputBindings.InputGate(inputType, keyCode, action)`, `InputBindings.IsGroupEnabled(context, group)`. |
| `…InputController.InputProcessor` | **Long press:** d-pad down held 0.3 s presses Emote; a shorter tap presses and releases Inspect at release. Its other actions (SuperJump0) take it as before. `Processor:Tick(now)` runs it. ReleaseAll, ResetGamepad and CancelAction drop pending presses. **Gated keys:** 4 drives the Special only when "Slot" is on at the press. **`Processor:SetSuppressed(action, on, now)`:** turns an action off like a context does. |
| `…Controllers.InputController` | **Signals:** `EmotePressed`, `SlidePressed`, `MeleePressed`, `CursorFreeChanged(free)`, `BoardToggled`. **Left Alt** (UserInputService, outside InputConfig) holds the cursor free in Gameplay: an extra `SetCursorFree` reason `"HudAlt"`, and Fire is suppressed meanwhile. It is cleared on focus loss, text box focus, the Roblox menu and device change. **Methods:** `IsCursorFree()`, `ToggleBoard()`. `processor:Tick` runs each render step. |
| `ReplicatedStorage.Shared.Config.TouchConfig` | **Round buttons** `Melee` (84 u at −200, −372) and `Slide` (94 u at −91, −372); ButtonOrder has 9. **HUD buttons** `Emote` (Action Emote) and `Board` (112 px, Gap 14), `HudExtras`. `HudButtonActions` gains Emote. |
| `…MobileController.TouchLayout` | **EMOTE then BOARD** sit below the live map card, left-aligned (`Layout.EmoteButton` / `BoardButton`). There are none without a card (the standalone MAP column). `findOverlaps` checks them. **Zones:** Chat 14's retired InkHud zones are replaced. SpecialOrb is dropped. KillFeed is now the designer HUD's top-right feed, in scale: (0.78, 0.08)–(0.99, 0.37). |
| `…MobileController.TouchView` | `EmoteButton` / `BoardButton` (INSPECT's look), placed from the layout and shown while `RenderState.ExtrasShown`. |
| `…Controllers.MobileController` | **EMOTE tap:** an Emote press, like INSPECT. **BOARD tap:** `InputController:ToggleBoard()`. MELEE / SLIDE are dimmed while the map is open. The Inspect / Audit snapshots cover the new buttons. **DevBridge:** `EmoteTap`, `BoardTap`. |
| `…UIController.MatchHud.KeyHints` | Special fallback "4". Alias `Board` → TAB / "". The new actions read their bindings through Glyphs. |
| `ReplicatedStorage.Shared.Input.Glyphs` | Touch names EMOTE, SLIDE, MELEE. |
| Specs | `CrossPlatform/Coverage`, `CrossPlatform/TouchLayout`, `CrossPlatform/TouchParity`, `CrossPlatform/Glyphs`, `Hud/HudText`, `InputCamera/InputProcessor`, `Weapons/InspectGate`. They now expect the new bindings and skip the new-only cases when the flag is off. |

**Why the touch EMOTE / BOARD sit below the card, not under INSPECT:**
- Continuing the SETTINGS / INSPECT column beside the card puts BOARD on the resting move stick on phones (844×390: BOARD 89–147 × 234–291, stick circle centre (174, 287), r 64).
- The standalone MAP column has no room for two more 112 px buttons on a landscape phone under the Roblox top-bar inset (the column would end at 801 of 760 design px).
- `tools/geometry_check.py` checked the chosen spot clean on all 21 spec screens.

**Why SLIDE is 94 u, not 100:** at 100, a thumb on SPECIAL's top edge would hit SLIDE (TouchLayout.hitTest picks the nearest centre).

## Final key table

| Action | Keyboard / mouse | Gamepad | Touch |
|---|---|---|---|
| Emote | B | hold d-pad down 0.3 s (a tap = Inspect) | EMOTE (below the map card) |
| Slide | C | LB | SLIDE (above SPECIAL) |
| Quick Melee | F | R3 (shows "RS" on Xbox, "R3" on PlayStation) | MELEE (above RELOAD) |
| Special | 4 (Gameplay only) and Q | Y | SPECIAL |
| Inspect | V | d-pad down tap | INSPECT |
| Slot cycle | mouse wheel (both ways) | RB (wraps 1 → 2 → 3 → 1) | HUD slot row |
| Slots 1-3 | 1 / 2 / 3 | d-pad ← ↑ → | HUD slot row |
| Reload | R | X | RELOAD |
| Score-Board | hold Tab (MatchHud) | — | BOARD → `BoardToggled` |
| Settings | K (InputRouting) | Start | SETTINGS |
| Lobby | L (MatchHud) | — | — |
| Free the cursor | hold Left Alt | — | — |

These keep winning:
- Held map: 4 = Super Jump pin 4; d-pad down = base.
- Equip frame (CAS 3100): 1-4, Q / E, LB / RB, pad X / B.
- Lobby (Menu context; InputRouting 3050): F = Deploy, R = Skin, Q / E tabs.

## Specs (Filtered only)

| Filter | Result |
|---|---|
| CrossPlatform | 91 / 0 / 0 before the coordinator's swap, and 91 / 0 / 0 after it, once TouchLayout.spec stepped the GameplayNew binder (below). |
| Hud/HudText | 8 / 0 / 0 |
| InputCamera | 136 / 0 / 0 |
| Weapons/InspectGate | 22 / 0 / 0 |
| Hud/HudCues, Hud/Leaderboard, Hud/Emote, Hud/GameplayNew, Menus/OnboardingProfile, Menus/HudFollowUps, UIKit/BigText, SuperJump/Map/MapHint | all pass |
| Rollback (`GameplayNewInput = false`) | CrossPlatform 83 / 0 / 8 skipped, HudText 7 / 0 / 1, InputCamera 136 / 0, InspectGate 22 / 0. The rolled-back config has 24 actions (last Inspect), 7 round buttons and no HUD extras. The attribute was set back to true. |

**After the coordinator's swap (live GameplayHUDScreen `Layout = GameplayNew`):**
- The first run failed TouchLayout's "keeps EMOTE, BOARD, MELEE and SLIDE clear of the designer HUD" on 1366×1024, 1920×1080 and 2560×1080. MELEE / SLIDE sat on `Screen.WeaponName`.
- Cause: the spec's `withLiveTouchHud` stepped only GameplayScreen. In the game, MatchHud also steps `MatchHud.Screens.GameplayNew`, which on touch hides WeaponName and moves GunSlots to the bottom-centre row (Slot4 hidden).
- Fix (coordinator's request): `withLiveTouchHud` now also steps that binder (same HudStore, same frame) when the template's `Layout` is "GameplayNew", and destroys it afterwards (`hunks/TouchLayout.spec.v2.json`).
- Result: CrossPlatform 91 / 0 / 0.
- Measured: GunSlots on touch at 1080p is 767–1282 × 929–1059, clear of MELEE (centre 1776, 812) and SLIDE (1854, 812). At 844×390 GunSlots is 357–543 × 335–382 vs MELEE (741, 199). At 390×844 it is 156–260 × 763–790 vs MELEE (320, 619). Neither side needs to move.

## Live checks owed (coordinator runs playtests)
- **Keyboard:**
  - B / C / F fire EmotePressed / SlidePressed / MeleePressed in a round;
  - 4 and Q use the Special; F no longer does;
  - 4 on the held map picks pin 4; 4 on the Equip frame picks loadout 4;
  - F deploys in the lobby; R cycles skins in the shop.
- **Left Alt:**
  - the cursor shows and the mouse unlocks; Fire stops while held;
  - a HUD row click works; release relocks;
  - Settings opened with Alt held stays free after release.
- **Gamepad:**
  - a d-pad down tap inspects (on release); a 0.3 s hold emotes; d-pad down on the held map = base;
  - LB slides, R3 melees, RB cycles and wraps, Y uses the Special.
- **Touch** (`UIController.DevBridge Device "Touch"` plus the real emulator):
  - MELEE / SLIDE in the cluster, EMOTE / BOARD below the card;
  - BOARD toggles the board once MatchHud listens to `BoardToggled`;
  - `MobileController.DevBridge:Invoke("Audit")` is clean on the new HUD;
  - `EmoteTap` / `BoardTap` return true.
- **Rollback:** a fresh join with `GameplayNewInput = false` has the old bindings.

## Roll back
- Set the `GameplayNewInput` attribute on `ReplicatedStorage.Shared.Config.InputConfig` to false. New joins (and Studio playtests) get the bindings before 2026-10-14:
  - Special F / Q, pad Y / R3; LB cycles back;
  - no Emote / Slide / Melee actions;
  - 7 touch round buttons, no EMOTE / BOARD;
  - no Left Alt cursor.
- Code rollback: every `before/` file is the exact pre-change source (the checksums in `before/CHECKSUMS.tsv` matched live before the push). Push them back with multi_edit or the reverse of `hunks/*.json`.
