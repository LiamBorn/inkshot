# GameplayHUDNew build: input session (2026-10-16)

Scope: PLAN.md §4 / §5 / §8 and D6 / D7 / D8 / D14 / D18; CONTRACT.md "input". Everything was done in the WIP place, in
Edit mode. No playtest was run, and nothing outside the input files was edited.

## What is live

1. **The Special is on X** (`InputConfig` Special `Keys = { X }`). Pad Y and touch SPECIAL are unchanged.
   - 4 and Q are free. In gameplay, 4 does nothing (the gun row is slots 1-3). On the held map, 4 is still Super Jump
     pin 4. X works on the held map too, as Q did.
   - The `KeyGroups` 4 → "Slot" gate is gone while HudNew is on.
   - G is still the grenade (pad B, touch BOMB). **Z stays unbound** (Ability 2 is SOON), and
     `InputProcessor.spec` still pins Z as unbound.
   - The KeyBinds Special row now defaults to `{ "X" }`, read from InputConfig. There are still 18 rows.
2. **B: Emote, or Drop while you carry the flag (D6 ★A).** New module
   `StarterPlayer.StarterPlayerScripts.Client.Controllers.InputController.FlagCarry`.
   - It listens to `ObjectiveUpdated` (s2c, already sent to every client). A flag whose Status is "Carried" and whose
     CarrierId equals the local Player's `CombatantId` attribute is ours.
   - While carrying, the Emote action (B, holding d-pad down, touch EMOTE through `SetVirtualAction`) sends the existing
     `RequestObjectiveAction { ObjectiveId, Action = "DropFlag" }` instead of firing `EmotePressed`. **No new remote.**
   - Only one request goes out per carry. Until the server answers (or 1.5 s pass, `FlagCarry.PendingSeconds`), more
     presses send nothing, so a double tap never triggers ObjectiveService's "not carrying" violation report.
   - Outside a live phase, a press while carrying is swallowed: nothing is sent and no emote opens.
   - New `InputController:PressEmote()` does exactly what B does, for the HUD's button.
   - The KeyBinds Emote hint now reads "Open the emote wheel. While you carry the flag, drop it." (HudNew only).
3. **Menu hint K (D7 ★A).** `KeyHints.text("Menu", device)` gives the same as "Settings": "K" on keyboard, "MENU" on a
   pad, "" on touch. K stays reserved and LobbyController.InputRouting still opens Settings with it.
   - Other new KeyHints names: "Drop" (the Emote key), "Grenade" (the SubWeapon key) and "Ability2" ("Z", no pad key).
   - The Special now reads "X" / "Y".
4. **Rollback switch:** the `HudNewInput` attribute on `ReplicatedStorage.Shared.Config.InputConfig` (now `true`).
   - Setting it to `false` brings back the Special on 4 (Gameplay only) / Q, the plain B emote, and the old hint texts.
   - It is read when the module loads, so it takes effect on the next join. Script: `rollback.lua`.
   - `HudNew` is exported from InputConfig and is true only when `GameplayNew` is also on.

## API for the HUD (lead)

```lua
local InputController = require(Controllers.InputController)   -- MatchHud already has it as self._options.Input
local FlagCarry = InputController.FlagCarry                    -- or require(Controllers.InputController.FlagCarry)
FlagCarry.Hint()            --> "Drop" | "Emote"   the word on the B hint (respects the HudNewInput switch)
FlagCarry.CanDrop()         --> boolean            B drops now (switch on and carrying)
FlagCarry.IsCarryingFlag()  --> boolean            pure state, ignores the switch
FlagCarry.Changed:Connect(function(carrying: boolean) ... end)  -- re-read Hint() here
InputController:PressEmote() --> "Drop" | "Emote"  the Emote / Drop button's click: same as pressing B
KeyHints.text("Emote" or "Drop", device)    --> "B" / d-pad-down glyph / ""
KeyHints.text("Menu" or "Settings", device) --> "K" / "MENU" / ""
KeyHints.text("Special", device)            --> "X" / "Y" / ""
KeyHints.text("SubWeapon" or "Grenade", device) --> "G" / "B" / ""
KeyHints.text("Ability2", device)           --> "Z" / "" / ""   (unbound: the HUD reads Z itself for the SOON shake)
```

- Studio preview: `FlagCarry.Inject({ ObjectiveId = "Flag2", Kind = "Flag", State = { Status = "Carried", CarrierId = <your CombatantId> } })`
  makes the hint read "Drop". This works in Studio only.
- **MatchHud's `Emote` click today fires `EmotePressed` directly**, which skips the drop. The new binder (or MatchHud's
  `Emote` entry, MH ~line 685) should call `input:PressEmote()` when it exists. Suggested line:
  `if type(input.PressEmote) == "function" then input:PressEmote() elseif not fire("EmotePressed") then ... end`.
- HudKeycaps needs no input change: `keysFor("Special")` reads InputConfig, so it is `{ X, ButtonY }` now.

## Checksums (`(h*31+byte) mod 2^32`, whole Source)

| Script | Before (contract / pull) | After (live, verified) |
|---|---|---|
| `Shared.Config.InputConfig` | 17246 / 516969458 (then 18123 / 51397009 after the Teleporting edit) | **19449 / 3195665017** |
| `Shared.Input.KeyBinds` | 28731 / 222017565 | **29008 / 1701702372** |
| `Client.Controllers.InputController` | 29328 / 1318595711 (then 30238 / 3583866223 after the Teleporting edit) | **32079 / 1761627825** |
| `…InputController.FlagCarry` (new) | – | **10937 / 1745787624** |
| `…MatchHud.KeyHints` | 4225 / 2870121665 | **5197 / 2448401514** |
| `KeyBindsController` | 14287 / 3892378412 | unchanged (no change needed) |
| `Tests.UI.Layout.spec` | 4409 / 1146200365 | 4603 / 3901635716 |
| `Tests.InputCamera.KeyBinds.spec` | 16762 / 1157083901 | 16895 / 2435312090 |
| `Tests.InputCamera.InputProcessor.spec` | 23865 / 3094097025 | 24408 / 2041639612 |
| `Tests.InputCamera.FlagCarry.spec` (new) | – | 7953 / 2437718619 |
| `Tests.CrossPlatform.Glyphs.spec` | 10892 / 672693231 | 11221 / 3106921356 |
| `Tests.CrossPlatform.TouchParity.spec` | 8563 / 2461503690 | 8672 / 1291283986 |
| `Tests.CrossPlatform.Coverage.spec` | 16029 / 4277287986 | 18681 / 2380443812; then the Teleporting stream added a Map tap-latch case on top (live 19940 / 3073714358 at 16:5x, my X case intact) |

Local copies: `pull/` (the sources as pulled; `*.v2.lua` = after the Teleporting edit; `final.*` = live after my push),
`after/` (= final), `new/FlagCarry.lua`, `specs/`.

**A merge happened.** Between my pull and my push, the **InkShot Teleporting build's camera-input stream**
(`reference/teleport_inkshot/build/RULES.md`) edited InputConfig and InputController. It added the Map `TapLatch` /
`MapLatch` switch and `InputController:Release`. Its rules also claim InputConfig, InputController(+InputBindings) and the
CrossPlatform / InputCamera specs. My checksum guard caught the change. I re-pulled both scripts and applied my edits as
exact-string `multi_edit` hunks over their version (diffs checked: theirs kept, only my hunks added). The specs,
KeyBinds, KeyHints and FlagCarry were pushed whole: each was checksum-unchanged at push time, or new.

## Specs (filtered, Edit mode, FreshRequire)

- `UI/Layout`: **9 passed, 0 failed**.
- `InputCamera`: **192 passed, 1 failed**. The new FlagCarry spec (8 cases) and the KeyBinds rows passed.
- `CrossPlatform`: **90 passed, 1 failed, 1 skipped**. The skip is the old "4 is the Special" case, which runs only with
  `HudNewInput = false`. The new X case and Coverage (no keyboard-only action) passed.
- The 2 failures are **not from this change**. Both expect a quick M tap to fire "-Map", and the Teleporting build's new
  Map `TapLatch` (0.3 s) now keeps the map open after a tap:
  - `InputCamera/InputProcessor > device parity > keyboard/mouse and gamepad produce the same abstract action stream`
    (`:223`, the scripted session taps M);
  - `CrossPlatform/TouchParity > lets the open map block FIRE and BOMB but not JUMP, like holding M` (`:163`).
  Their camera-input stream owns those specs and is still mid-edit (only `before/` exists there). It should update both
  specs, or the lead should.

## Lines the lead must update (not my files)

The exact hunks are in `for_lead/spec_hunks.md`:
- `Tests.Hud.HudCues.spec:434-438`: `has("Special", Four)` and `has("Special", Q)` now fail. Expect X instead (the
  rollback keeps 4 / Q). The `#HudKeycaps.Caps == 14` line (`:453`) changes only if you add caps.
- `Tests.Hud.HudText.spec:112, 120, 136-142`: the Special cap is "X", and `Glyphs.All("Special")` now has one key, not
  two ("4" and "Q").
- Cosmetic: the HudKeycaps header still says "Special InputConfig: F, Q / Y, R3". The InkShotLayout `FALLBACK_BINDS`
  Special row `{ "Four", "Q" }` (Menus.Model.InkShotLayout:70) is used only when KeyBinds is missing.
- Touch: the touch EMOTE button's label stays "EMOTE" (MobileController.TouchView `EXTRA_TEXT`) but drops the flag while
  carrying. A "DROP" label would need `FlagCarry.Changed` in TouchView (not mine).

## Live checks owed (lead's playtest)

- X uses the Special in a round. 4 / Q do nothing in gameplay, and 4 picks pin 4 on the map. Pad Y and touch SPECIAL
  still work.
- CTF round: pick up the enemy flag, then:
  - the B hint reads Drop;
  - B drops the flag (the FLAG DROPPED! toast);
  - B emotes again after the drop;
  - a double-tap of B sends no refused request (no "Objective.Action" violation in the server log).
- The Settings CONTROLS tab shows Special = X.
- `HudNewInput = false` on the next playtest brings back 4 / Q and the plain B emote.
