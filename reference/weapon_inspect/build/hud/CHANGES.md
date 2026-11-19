# Weapon inspect build: hud piece (the Inspect pill, the Lobby key)

2026-11-10 · WIP place, Studio only, not published. Contract: `../CONTRACT.md`. Plan: `../../PLAN.md` "The pill (H1 – H5)",
"6. Rules and devices", D2 / D15 / D16 / D17.

**Status: built and in Studio. Every spec filter I ran passes, apart from two `Hud/HudScreens` cases that depend on the
editor camera and pass once it is level (see "Specs run"). No playtest by me: the lead runs the combined one.**

## What changed

The match HUD's key row ends in `V Inspect` instead of `L Lobby`. L no longer leaves a running match.

| Script | Before | After | Edits |
|---|---|---|---|
| `UIController.MatchHud` | 3588279555 (151199 B) | **3525177792** (157418 B) | 10, `edits/matchhud.json` |
| `MatchHud.Screens.GameplayHUDNew` | 212325839 (60820 B) | **3942381390** (62122 B) | 4, `edits/gameplayhudnew.json` |
| `GameplayHUDNew.Trythis` | 1644431933 (43878 B) | **1152125194** (51656 B) | 26, `edits/trythis.json` |
| `MatchHud.HudKeycaps` | 601634423 (21478 B) | **3343841103** (21855 B) | 2, `edits/hudkeycaps.json` |
| `MatchHud.KeyHints` | 3584299131 | unchanged | none needed |

All four were pushed with exact-string `multi_edit`, checked against the local `after/` copy by checksum and compiled
with `loadstring` right after the push. Exact copies: `before/`, `after/`.

### Template: `StarterGui.UI.GameplayHUDScreen.Screen.KeyBar`

- **Added `InspectBtn`**: a copy of `LobbyBtn` in the same box (same Position / Size / ZIndex, `DW` 143.0769, `DX` 1739.923,
  `DH` 31, `DY` 1029, `PadShift` 0), key `V`, word `Inspect`, `Fold = false`. Its letter and word boxes are set for
  those words the way the row lays them out.
- **`LobbyBtn` kept**, saved with `Visible = false` (the lead's OK) so the editor does not show two pills on one spot.
  The binder sets both pills' `Visible` from the switch when it binds.
- **Attributes on the KeyBar:** `LastPill = "Inspect"` (the switch) and `LastPillNote` (what it does).
- A copy of the KeyBar as it was is parked at `ServerStorage.WeaponInspect_Rollback_Hud.KeyBar_before`.

### Trythis (the key row's binder)

- The fourth hint is `InspectBtn` when the bar has it and `LastPill` is not "Lobby"; otherwise today's `LobbyBtn` row.
  Read once, at bind. The other button is hidden and takes no room.
- A click asks `ctx.Act("Inspect")` (MatchHud's existing Inspect action, which fires `InputController.InspectPressed`).
- **Press (H2):** the dip, the spring and the left-end splat play when an inspect **starts** (`info.InspectStartedAt`)
  and on a click. Not on the bare V key: a refused V starts nothing, and neither does the pad's d-pad held for the
  emote wheel.
- **Lit (H3):** while `info.InspectActive`, rim and word go white over 0.12 s and back over 0.2 s; the rim is 1.75 times
  as thick at full light (`Trythis.LitIn / LitOut / LitRim`). The thickness follows whatever UiScale sets as its rest.
- **Refused (H4):** `info.InspectRefusedAt` shakes it (`Trythis.shake(rt, 0.3, 3, 26)`) with the white flash.
  `ctx.Refuse` (the error sound) is never called for it.
- **Gamepad (D17):** the pill stays (`Fold = false`), so the pad row is Settings, Grenade, Inspect. Its key reads
  `Trythis.PadInspect = "\u{25BC}"` (▼), a HUD-local override: `KeyHints.text` still says "DOWN" for every other screen.
  **To go back to "DOWN": set that one constant to `nil`.**
- New: `Trythis:LastPill()`, `Inspect().LastPill`, `Inspect().Lit`.

### GameplayHUDNew

`:LastPill()` (nil without the key hints), `Inspect().LastPill`, and three new optional `StepInfo` fields. The info
table already went to Trythis untouched, so `LobbyText` / `LobbyTone` flow as before.

### MatchHud

- `_hookInspect` also stamps the inspect for the pill on the frame clock: every start, whether one plays, and a refused
  press. `WeaponController.InspectRefused` is read defensively (type-checked, skipped when missing), so this did not
  need the lead's push first.
- `Step` passes `InspectActive` / `InspectStartedAt` / `InspectRefusedAt` beside `LobbyText` / `LobbyTone`.
- New `:LastPill()` ("Inspect" / "Lobby" / nil while no HUD is bound) and `:PressLobbyKey()` (what L does). The L
  handler in `_hookLobbyKey` now calls `PressLobbyKey` on live sources.
- `Inspect().InspectPill = { LastPill, Active, Starts, Refusals, Reason }`.
- **Untouched:** `PressLobby`, `PressDeathLobby`, `leaveAfterMatch`, `actions.Lobby`, the pad Y binding.

**What L does now**

| Row | L |
|---|---|
| Inspect pill | The death screen's LOBBY if one is up; else only the leave after the match. **Never leaves a running match.** |
| Lobby pill (`LastPill = "Lobby"`), a template without the Inspect pill, no HUD bound yet | Exactly as before: the death screen's LOBBY, else `PressLobby` |

The last line is the lead's answer 2: the "Lobby" setting is the rollback, so anything that is not known to be the
Inspect row keeps the old path. One consequence: in the short window before the HUD binds, L still takes the old path
even when the template says "Inspect".

### HudKeycaps

The Inspect cap's path is `KeyBar.InspectBtn.Keycap` (was the stale `Controls.InspectKey.Keycap`). Still 13 caps; both
Lobby caps stay.

## Switch

`LastPill` on `StarterGui.UI.GameplayHUDScreen.Screen.KeyBar`: **"Inspect"** (new, set) / **"Lobby"** (today's pill and
today's L key). Read when the HUD binds, so a change takes effect on the next join.

## The pill's box (measured on bound copies, both settings)

| Pill | Width | x at 1080p | Same in both settings |
|---|---|---|---|
| Settings | 143.077 | 1178.94 – 1322.02 | yes |
| Leaderboard | 217.596 | 1341.10 – 1558.69 | yes |
| Grenade | 143.077 | 1577.77 – 1720.85 | yes |
| **Inspect** (was Lobby) | **143.077** | **1739.92 – 1883.00** | the Lobby pill's exact box |

`V` measures 26.0 and `Inspect` 53.0 Figma px, so the pill needs 101 of the 120 px minimum (`L Lobby` needed 87).

Pad row: `MENU Settings` 215.2 px (1343.48 – 1558.69), `B Grenade` 143.08 (1577.77 – 1720.85), `▼ Inspect` 143.08
(1739.92 – 1883.00). The arrow measures 29 px. With "DOWN" instead the pill would be 217 px.

## Specs

**Changed** (single-match replacements from `edits/specs.json`; before copies in `before/specs/`, after in `after/specs/`):

| Spec | Before | After | Why |
|---|---|---|---|
| `Hud/FinalHud` | 821680334 | 2473840241 | The row's last click is Inspect; `KeyBar.InspectBtn.Keycap` is a kept part |
| `Hud/GameplayHUDNew` | 3411158567 | 849927472 | Its "Trythis-era template" copy drops the Inspect pill, as such a template has none |
| `Hud/GameplayShowcase` | 2769494439 | 2497416874 | The press splat check covers the Inspect pill too |
| `Hud/HudCues` | 467642061 | 1799372597 | The live template has the Inspect cap |
| `Hud/HudScreens` | 3810920846 | 604645113 | Line 1022: the stale `Controls.InspectKey` rect is now `KeyBar.InspectBtn` |
| `MatchEnd/MatchServerLobbyKey` | 118465120 | 2593810245 | It pins MatchHud's source text: the L handler and `PressLobbyKey` |

`Hud/HudScreens` has no copy on disk (87 KB); its untouched copy is in the Studio rollback folder.

**Added:** `Hud/InspectPill` (2461390207, 33437 B; `after/specs/Hud.InspectPill.spec.lua`), 13 cases: the template; the
box equals the Lobby box; "Lobby" and a template without the pill bind the old row; click; press on a start; lit;
refusal without `Refuse`; three pills on a pad with the arrow; a rebound key; the key cap; MatchHud's stamps and the
click reaching `InspectPressed`; a controller without `InspectRefused`; L with both settings; no HUD bound, the death
screen first, after the match.

**Not changed, expected to pass as they are:** `Hud/WeaponsFrameSettings` (runs on the parked FinalV3, which has no
Inspect pill: it now also proves the old row), `Hud/StripFeed`, `Hud/HudText`, `Hud/DeathLeave`, `InputCamera/KeyBinds`,
`InputCamera/KeyBindsRuntime`.

### Specs run (2026-11-10, about 21:01 – 21:03, Edit mode, under the lock, with `task.spawn`)

| Filter | Passed | Failed | Skipped |
|---|---|---|---|
| `Hud/InspectPill` (new) | 13 | 0 | 0 |
| `Hud/` (every Hud spec, the one above included) | 647 | 2 | 3 |
| `Hud/HudScreens` again, editor camera level | 37 | 0 | 0 |
| `MatchEnd/` | 281 | 0 | 0 |
| `InputCamera/KeyBinds` (KeyBinds and KeyBindsRuntime) | 31 | 0 | 0 |
| `CrossPlatform/TouchLayout` | 25 | 0 | 0 |
| `UIKit/UiScreens` | 16 | 0 | 0 |
| `UIKit/UiPreload` | 10 | 0 | 0 |

The two `Hud/` failures are both `Hud/HudScreens > CombatTextScreen > (2026-11-06) Pop look …`. They read the Edit
camera, which was looking straight down; that is the known cause. With the camera level for the run (and put back
after) the whole spec passes, my line 1022 change included. The three skips are not in my spec.

My log lines are tagged `[HUDPILL]`.

## Rollback

- **Quick:** `KeyBar:SetAttribute("LastPill", "Lobby")`. No code changes; today's pill and L key from the next join.
- **Full:** paste `rollback.lua` into `execute_luau`. It restores the four scripts and six specs from
  `ServerStorage.WeaponInspect_Rollback_Hud`, removes `InspectBtn`, sets `LobbyBtn.Visible = true`, clears the switch
  and removes `Hud/InspectPill.spec`. A script is restored only while its live checksum is still the "After" value
  above; one that someone edited later is left alone and named in the report, so it can never wipe a later edit.
  Not run (it would undo the build). Compile-checked in Studio; the text checked there has the file's checksum
  (3666544854).

## Not verified (needs the playtest)

- How the pill looks on screen: hover, the lit fade, the shake, the splat, the pad row.
- **Whether "▼" draws in the row's font** (FredokaOne may fall back to another font for it). The lead checks this.
- The bare V key on a real keyboard: that a refused V only shakes and that the letter sinks.
- L in a live match (does nothing while alive), on the death screen and after a match.
- A pad's d-pad tap and hold.

## For the lead

- `WeaponController.InspectRefused` is there now (checksum 1573479953 declares and fires it), so the shake is wired
  end to end. Only the spec's stand-in signal has fired it so far.
- While my spec edits were not in yet (about 20:32 – 20:45 local), another session's spec run hit two failures that
  were mine: `Hud/FinalHud` ("Settings Board Grenade" vs "… Lobby") and `Hud/GameplayHUDNew` ("KeyBar.LobbyBtn false").
  Its log lines are tagged `[GIGGLE2-FAIL]`. Both specs are updated and pass now.
- A playtest at about 20:33 – 20:36 ran with the new row but the old MatchHud (pill shown, not lit, L still leaving).
  Playtests from 20:38 on had all four scripts.
- Not mine: the Controls page still describes the Lobby key as "Leave the round for the lobby."
  (`Shared.Input.KeyBinds`, row "Lobby").

## 2026-11-12 13:58Z: another build's hunks now sit on top of four of these scripts

The audit bug-fix batch ("Audit fixes: HUD, menus + UI kit", lead "Bug fix and cleanup"; rules
`reference/audit_cleanup/CONTRACT.md`) asked first and then edited four scripts this piece also touched. None of the
weapon-inspect lines changed: in each script the counts of "Inspect", "inspect", "LastPill" and "Lobby" are the same
before and after (checked against their before copies in `ServerStorage.AuditRollback.Hud`, 14:00Z), and that
session ran `Hud/InspectPill` 13 / 0 and `Menus/SettingsLobby` 32 / 0 on the live code afterwards.

| Script | Before their hunks | Now | What they changed (their words) |
|---|---|---|---|
| UIController.MatchHud | 3525177792 (157418 B) | 2661234697 (157814 B) | `stepScreen` calls `pcall(body)` without a wrapper closure; `noteMatch` clears the per-match error counts and calls `EnemyBars:Reset` |
| MatchHud.KeyHints | 3584299131 (6468 B) | 2241947580 (7892 B) | `KeyHints.text` answers cached per device + action; cleared on `KeyBinds.Changed`, the KeyBinds Enabled switch, gamepad connect / disconnect, and at most 0.5 s old |
| MatchHud.Screens.GameplayHUDNew | 3942381390 (62122 B) | 957657885 (62954 B) | config modules required once; the BASE transparency table is strong (was weak-keyed); the Z refusal also needs the ScreenGui Enabled |
| GameplayHUDNew.Trythis | 1152125194 (51656 B) | 413383518 (52003 B) | `held()` without a per-call table / closure |

So this piece's `rollback.lua` now refuses for these four (it gates on its own after-checksums), which is right. To
take the weapon-inspect HUD piece out: its switch (`KeyBar` attribute `LastPill = "Lobby"`) still works; for the
scripts, roll their build back first (`reference/audit_cleanup/audit-hud-ui/rollback.lua`). They said `HudKeycaps`,
`Menus`, `SettingsFinal` and `FinalLayout` were not touched yet and that those hunks will be sent here first.

**Second landing (2026-11-12, 21:58Z).** `UIController.MatchHud` is now **2382187764** (157841 B; 2661234697 after
their first hunks, 3525177792 as this piece left it): their fix #56 has the HUD call `GameplayScreen:RefreshKeys()`
instead of writing the screen's `_device`. Checked from this side at 22:04Z (read-only): the live checksum; their
before copy `ServerStorage.AuditRollback.Hud.MatchHud_before` is this piece's 3525177792 byte for byte; between it
and the live script 5 lines went and 9 came, none of them mentioning Lobby, Inspect or LastPill, and the counts of
`Lobby` (126), `Inspect` (82), `LastPill` (13), `PressLobby` (18), `_hookInspect` (5), `SetInspecting` (3) and
`InspectRefused` (7) are unchanged. `KeyHints`, `GameplayHUDNew` and `Trythis` are as in the table above, and
`HudKeycaps` is still this piece's 3343841103. Their run afterwards: `Hud/InspectPill` 13 / 0. The rollback order is
as above (theirs first). Their edits to `Menus` and `SettingsFinal` landed in the same push: see
`../settings/CHANGES.md`.
