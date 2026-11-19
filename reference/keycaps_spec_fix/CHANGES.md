# KeyBindsRuntime HudKeycaps spec fix (2026-11-06, side session of the 11-06 bug batch)

The failing case: `ServerStorage.Tests.InputCamera["KeyBindsRuntime.spec"]` › key texts › "HudKeycaps press their caps
with the keys in force (mouse buttons too) and refresh on Changed", line 225:
`expected deep equality (nil ~= {1="Reload"})`. It failed in every run, alone too, and every build since 2026-11-02 had
to explain it away.

## Cause: the spec was stale. The HUD code had no bug.

- The case builds two `HudKeycaps` on an empty Folder and reads their `_byKey` map. That map holds the keys of every cap
  row in `HudKeycaps.Caps`. Line 225 expects `_byKey[R] = { "Reload" }`, so it needs a cap row whose Action is "Reload".
- The only Reload cap row ever was `{ Action = "Reload", Path = "KeyBar.ReloadBtn.Keycap" }`. It was added on 10-14 for the
  GameplayNew HUD's key bar and was still there on 10-15, when the rebind build wrote this spec
  (reference/settings_inkshot/build/rebind/after/HudKeycaps.lua:84).
- The **2026-10-28 old-HUD cleanup, stage 1** removed it on purpose, together with the GameplayNew template and binder:
  `HudKeycaps` went from 21929 / 2607741112 to 21478 / 601634423 and from 19 caps to 13
  (reference/final_gameplay_hud/build/cleanup/STRIP.md, stage 1 table; the patch is
  final_gameplay_hud/build/cleanup/strip/stage1/edits/HudKeycaps.py).
- That stage ran the Hud, CrossPlatform, UIKit, Lobby, Quests, SuperJump and Settings filters, but not InputCamera. So
  the break went unnoticed until the next full suite on 11-02. The FinalSettings coordinator traced it that day and left
  it for the HUD's owner (reference/final_settings/build/coordinator/CHANGES.md:80).
- Live HudKeycaps is still 21478 / 601634423, the stage-1 "after" text. Nothing has changed it since.

### No real keycap bug: checked against the live HUD
On the live template `StarterGui.UI.GameplayHUDScreen` (Version FinalV2, Design Final), every **visible** key cap that
can sink has a HudKeycaps row, and its keys are right:

| Visible cap | HudKeycaps action | Keys pressing it (inputsFor) |
|---|---|---|
| `Minimap.Keycap` | Map | M, ButtonSelect |
| `KeyBar.BoardBtn.Keycap` | Scoreboard | Tab (or the rebound Leaderboard row) |
| `KeyBar.SettingsBtn.Keycap` | Settings | K, ButtonStart |
| `KeyBar.GrenadeBtn.Keycap` | SubWeapon | G, ButtonB |
| `KeyBar.LobbyBtn.Keycap` | Lobby | L |

- The template does have a Reload cap, `Actions.ReloadKey.Keycap`, but it is hidden: `Screen.Actions` has Visible =
  false, and GameplayScreen keeps the old Actions row hidden whenever a KeyBar exists (true of every template since
  10-08). GameplayScreen still writes the device's reload key into that cap (KeyHints "Reload").
- `InkWarning` clones that cap for its RELOAD / NO INK prompt. HudKeycaps never had a row for it, before or after the
  cleanup, so it never sank on R. Nothing regressed there.
- Not in HudKeycaps' scope, and never were caps: the gun cards' `GunSlots.SlotN.Badge.Key` and the ability row's
  `Abilities.AbilityX/G/Z.Key`.

## Fix: the spec now uses the live Grenade cap (SubWeapon)
The spec is the side that was wrong, so it now tests an InputConfig-bound action that has a live cap:
SubWeapon, `KeyBar.GrenadeBtn.Keycap`, G on keyboard and pad B. The case still checks the same things:
- `keysFor` gives the keys in force, then the pad button.
- A rebind to T moves the listening caps on `KeyBinds.Changed`.
- The old key frees up (G nil), and a mouse-button rebind (Leaderboard to MouseButton3) presses the Scoreboard cap.
- The manual (`Input = false`) caps change only on `:RebindKeys()`.

One assertion was added: the pad button stays mapped after the rebind (`liveKeys[ButtonB] = { "SubWeapon" }`). There is
also a dated header note and a comment at the case. HudKeycaps and every other script are untouched.

| Script | Before | After |
|---|---|---|
| `Tests.InputCamera["KeyBindsRuntime.spec"]` | 11718 / 1017624024 | 12175 / 4219645385 |
| `MatchHud.HudKeycaps` (not edited, for reference) | 21478 / 601634423 | unchanged |

Checksums are `(h*31+byte) % 2^32`. The "before" copy matched live byte for byte. It is also identical to the 10-15
copies in settings_inkshot/build/rebind/after/ and gameplay_hud_new/build/input/pull/, so the spec had not changed since
it was written. The push went through `ScriptEditorService:UpdateSourceAsync` (the name has a dot), with 4 exact-string
edits guarded by the before checksum. Live was re-read after the push: 12175 / 4219645385 OK.

Files here:
- `before/KeyBindsRuntime.spec.lua`, `before/HudKeycaps.lua`: the live copies.
- `after/KeyBindsRuntime.spec.lua`: the pushed text.
- `edits.py`: builds `after/` and `edits.json` from `before/`.
- `gen_push.py`: builds `push.lua` and `rollback.lua`.
- `push.lua`: the snippet that was run.
- `rollback.lua`: the reverse edits, guarded by the after checksum. Paste it into execute_luau (Edit) to undo.

## Specs (Edit mode, filtered only, no playtest)
| Filter | Before the push | After the push |
|---|---|---|
| KeyBindsRuntime | 9 / 1 / 0 (this case) | 10 / 0 / 0 |
| InputCamera | 222 / 1 / 0 (this case) | 223 / 0 / 0 |
| Hud | 724 / 1 / 3 (this case: the filter matches "HudKeycaps" in its name) | 725 / 0 / 3 |

All three filters are green, and no case failed that passed before. Live spec re-checked after the runs: 12175 / 4219645385.
The scratch attributes (`KeycapsFix_*` on ServerStorage.DevTools) were removed. From now on, any InputCamera or Hud
failure is new; it is not "the known KeyBindsRuntime one".
