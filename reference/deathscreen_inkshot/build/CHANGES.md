# InkShot death screen — LIVE in WIP (2026-10-17)

The request: "Now implement this plan within the game 1. Import from figma to roblox studio 2. Go with your
recommendations 3. Replace the current death screen with this one", for `../PLAN.md` (D1–D14, every ★ pick).

## What is live

`StarterGui.UI.SplattedScreen` is now the Figma **InkShot › DeathScreen** (1025:583), built by `template_inkshot.lua`
from the import (`StarterGui.UI.Drafts.SplattedScreen_InkShotImport`, see `../../deathscreen_inkshot_figma_export/`)
plus today's border; its gui attribute is `Layout = "InkShot"`. The previous template is parked as
`StarterGui.UI.Drafts.SplattedScreen_Deathscreen` (`Figma = "Splatoon UI › Gameplay HUD › DeathScreen (486:474)"`).
Name, DisplayOrder (22 from ScreenPolicy) and the screen count are unchanged.

| Decision | Built |
|---|---|
| D1 card only | Today's border (8 tiles + 9 cut-out drips, their Shine layers) is cloned in unchanged; only the card is new. |
| D2 corner number | `SpawnButton.Seconds` counts to the ready time in white (5 → 1), then to the automatic spawn in lime (5 → 1); "Auto respawn in n" lives in that number now (`Inspect().AutoText` keeps the words). |
| D3 SPAWN before ready | Grey face (#E8E8EC → #BEBEC4 → #8C8C94), label at 75 %; lime (#E1FF98 → #AFFF00 → #72CC00) from the ready time with today's punch ×1.12, 4 green droplets and the "SpecialReady" cue; a press before then plays the error sound. |
| D4 the gun | `KillerGun.Render` shows the killing gun with its skin, by the LoadoutSelect's rule (EquipViewV3 renders; a skinned gun as its 3D model through `LobbyController.WeaponModels.icon`). The skin comes from the killer's own slots in the match Store (no server change). |
| D5 grenades, specials, the sea | Their own picture (the Tall / Icon boxes); nothing in the gun spot for the sea, no killer or melee; the line reads "Splatted into the sea". |
| D6 HP colour | Lime as drawn; red #FF8B7A → #FF2B2B with a white pulse (1.6 Hz) at 25 % or less. |
| D7 HP live | `host.KillerHealth(id)` (MatchHud → Store HP / MaxHP / Alive / Present) every frame; a drop drains in 0.35 s behind a white ghost. |
| D8 killer splatted | The bar empties, the headshot greys (0.25 s) and the red X (`AvatarWell.KillerDown`, the HUD roster's X) stamps. |
| D9 Super Jump hint | Gone (M still opens the map); `SetHintKey` is kept and does nothing. |
| D10 key cap | "SPACE" / the pad's A on SPAWN's left end, tilted −8°, popping in at the ready time (none on touch). |
| D11 new slime | None. |
| D12 weapon line | 2 px #0A0712 outline at 45 % transparency. |
| D13 phones | The card sits on a centred 16:9 `Board` inside the screen; the border stretches to the edges as today. |
| D14 LoadoutSelect | `EquipMotion` two-row fit ×0.82 (was ×0.86), so a two-row list ends above the card's avatar. |

Motion (all on the binder's own `Step`, no TweenService): every kept effect K1–K18 runs through V1's own functions
(`splatHit`, `splatFrame`, `dripCycle`, `dropFall`, `gooScale`, `cardMotion`, `readyTime`, `respawnNowState`, …);
new: the gun swings in from the right (from ×0.72, +14° → its tilt, peak ×1.06, 0.9 s), kicks once and gets a glint
(white silhouette + moving UIGradient, one upload per gun); the weapon line rises 22 px (1.28 s); the HP bar lands
with the avatar and fills; SPAWN lands in the countdown well's slot (2.0 s) with its number stamping each second;
hover ×1.05 and 3 px up, press 0.93 → 1.06 → 1 with a white flash and "SPAWNING..."; a shine crosses the ready
button every 2 s. `MotionStyle = "Goo"` still gives the goo look; `FullMotion = true` kept.

## Code (UIController.MatchHud.Screens and neighbours; checksum = (h*31+byte) % 2^32)

| Module | Bytes | Checksum | What |
|---|---|---|---|
| `MatchHud.Screens.SplattedScreen` | 1867 | 490879802 | NEW dispatcher: `V2.supports(gui)` (Layout = "InkShot" and a `SplatCard.SpawnButton`) → V2, else V1; `__index = V1` keeps every pure function |
| `MatchHud.Screens.SplattedScreenV2` | 74138 | 1554279036 | NEW binder, V1's API (new / Show / Update / Hide / IsShowing / GetTint / GetHeadline / SetHintKey / SetRespawnKey / TryRespawnNow / WantsCursor / Inspect / Step / Destroy) + `countFor`, `lineFor`, `gunFor`, `healthFraction` |
| `MatchHud.Screens.SplattedScreenV1` | 92121 | 1200720383 | today's binder, renamed, source unchanged |
| `UIController.MatchHud` | 124669 | 1600590918 | was 123322 / 600583338; host `KillerHealth(id)`, `killerSkinOf`, DeathInfo `KillerId` + `KillerSkin` |
| `MatchHud.Preview` | 20853 | 3575995169 | was 20405 / 4061138824; the Death scene's killer #4 has HP 118 and real loadout slots |
| `EquipController.EquipMotion` | 16584 | 498704270 | was 16390 / 4026682280; `Fit = 0.82` (D14) |

Unchanged (read, `before/`): `Store` 19664 / 61361296, `EquipViewV3` 84776 / 1187683378, `WeaponModels`
7296 / 2287490988, `KeyHints` 5197 / 2448401514. Local copies: `code/` (new), `pull/` + `before/` (before).
`code/parts/` + `assemble_v2.py` assemble the V2 binder.

## Template (`template_inkshot.lua`, 13828 bytes / 1199722397)

`SplattedScreen` (ScreenGui: ScreenInsets None, IgnoreGuiInset true, Enabled false, Layout "InkShot", FullMotion
true, Figma / FigmaNode / Note) › `Screen` › `Border` (today's tiles + `Drips`, ZIndex 0) and `Board` (16:9, ZIndex 5)
› `SplatCard` (DesignW / DesignH) › `Splat`, `SplatOutline`, `LeftGloss`, `BottomGloss`, `TopGloss`, `Droplet`
(today's tint art in the imported boxes), `AvatarWell` (today's, + `KillerDown` X), `SplattedBy`, `KillerName`,
`WeaponLine`, `KillerHealth` {`Track`, `Fill`, `Ghost`, `Flash`}, `SpawnButton` (ImageButton: `Face`, `Label`,
`Seconds`, `Shine`, `KeyCap`), `KillerGun` {`Render`, `Glint`}. 111 descendants (46 ImageLabel, 21 Frame, 9 TextLabel,
1 ImageButton, 1 CanvasGroup, the import's Scaler); every GuiObject anchored 0.5, 0.5. Uploads: the import's 9
pictures (README there) + 9 gun glints (`glints/glints.json`).

## Specs (ServerStorage.Tests.Hud)

| Spec | Bytes | Checksum | Change |
|---|---|---|---|
| `SplattedScreenV2.spec` | 24536 | 3102139814 | NEW, 13 tests: the pure rules (count / line / gun / health), the dispatcher both ways, the template contract, kept motion, SPAWN grey → lime → SPAWNING, CanRespawn false, live HP + ghost + red + X, sea / grenade / no killer, Update / Hide / Destroy, FullMotion + Goo |
| `SplattedScreen.spec` | 49905 | 423710034 | was 48899 / 718743976; drives `SplattedScreenV1` on `Drafts.SplattedScreen_Deathscreen` (the rollback stays tested) |
| `RespawnGrace.spec` | 11978 | 3511338013 | was 11644 / 3916354726; the ready checks branch on `Design == "V2"` (corner number 5 in lime, SPAWN) |

Results after the swap: Hud/SplattedScreen 46 / 0 (33 V1 + 13 V2), Hud/DeathFlow 25 / 0, Hud/RespawnGrace 6 / 0,
Hud/HudCues 18 / 0, Equip 119 / 0 (same as the baseline before any change: 33 / 25 / 6 / 18 / 119).
UIKit 126 / 3 / 1: the 3 are UiFx / UiFxOoze button tweens that wait real time and stall while Studio isn't drawing
(nothing here touches UiFx). Full suite: 6035 passed, 7 failed, 93 skipped (129 s). The 7: Maps/TidewaterPlaza "TestingMap validates" (known), and 6 real-time
tween timings that stall while Studio isn't drawing (a 0.05 s probe tween stayed at 0): UIKit/UiFx ×2, UIKit/UiFxOoze,
Lobby/LobbyDrips, Lobby/LobbySpawnShine ×2 (the same set as the 2026-10-14 runs; nothing here touches UiFx).
No game script outside the two binders reads the old card's parts (searched SuperJumpHint, RespawnLabel, Countdown,
SplatCard).

## Verified
- Smoke test (Edit, V2 on a clone): hit 0.96 at 0.2 s, flood 1.11 → 1, 24 drops falling, entered by 4.6 s, number
  5 → 1 white then 5 / 4 lime ("Auto"), face bebec4 → afff00, key cap, shine, HP 0.65 → 0.20 low, a press →
  one request + "SPAWNING...", killer down → X, the shotgun's render.
- Layout (Studio wasn't drawing, so no capture): the real binder laid out on a clone at 3.2 s (waiting) and 6.1 s
  (ready, killer down, a wide viewport), dumped and redrawn with the real art (`render_layout.py`,
  `captures/render_*.png`). Against the Figma frame at 16:9 (`captures/compare_figma_vs_studio_layout.png`) every
  part sits within a few px: avatar well, HP bar, SPLATTED BY, name, gun box, SPAWN, the corner number.
- Live playtest: skipped for now at the user's request (2026-10-17). Studio wasn't drawing (the window was in the background; RenderStepped doesn't fire in a playtest then,
so the match HUD never steps). Owed: a real splat by a bot (temp server Script, DamageService), check
`UIController.DevBridge` Inspect → Splatted.View.Design = "V2", the killer's gun / skin / HP, SPAWN grey → lime,
a press, the automatic spawn, M map and Tab.

## Rollback
`rollback.lua` (2155 bytes / 3319173339): `UI.SplattedScreen` (Layout = InkShot) → `Drafts.SplattedScreen_InkShot`;
`Drafts.SplattedScreen_Deathscreen` → `UI.SplattedScreen`. The dispatcher then binds V1; no code edits.
`swap.lua` (2158 bytes / 4079071797) redoes it. Run either through the checksum loader (serve.py on this folder).

## Not done / open
- The live playtest (above): owed, skipped for now by the user.
- Phone and gamepad layouts were checked by layout only (D13 board), not on a device.
- The glint pictures exist for the 9 guns in `glints/`; a gun added later shows no glint until one is uploaded.
- The Figma sample name is upper-case ("LIAMBORN"); names are shown as players typed them, as today.

---

# 2026-10-18 — SPAWN is the lobby's button

The request: "Remove the "Spawn" button within the Deathscreen that I made, and replace it with the "Spawn" button
from the lobby".

## What is live

`StarterGui.UI.SplattedScreen.Screen.Board.SplatCard.SpawnButton` is now a copy of the lobby's SPAWN button
(`StarterGui.UI.LobbyScreen.Screen.SpawnBtn`: `Blob` {`Bubble1-6`, `Body` (ShineMask), `Rim`, `Swirls`, `Shine`},
`Label` (the lobby's `Title`: Shadow + Text), `KeyCap` (the lobby's `Keycap`)), built by `template_spawn.lua`
(6921 bytes / 4234545633) in place on the live template. The screen as it was (with the Figma face) is parked as
`StarterGui.UI.Drafts.SplattedScreen_InkShotFigmaSpawn`.
- Same name, same ZIndex, centred where the old face was (10 design px higher), the lobby's shape (2.204), 300 design
  px wide. The corner number (`Seconds`) moved over at the top right; the key cap sits on SPAWN's left end (as D10)
  and widens for "SPACE" (square for one-letter keys, as in the lobby).
- Grey while it waits (D3 kept): each jelly picture has a `Grey` child (the same picture in grey: `art/spawn_grey`,
  8 uploads in `art/spawn_grey/uploads.json`); the binder fades them out over 0.15 s at the ready time.

Motion ("Jelly" mode in SplattedScreenV2; the lobby's numbers, copied from `LobbyScreen.Hud.Motion` and Hud's SPAWN
step so the death screen doesn't depend on the lobby HUD):
- once it can be pressed: it breathes (1.6 % squish every 2.2 s), its bubbles float, its swirls drift, and the lobby's
  shine (`UiFx.Shine` over Body's ShineMask, 0.8 s every 2 s) passes;
- hovered / selected: x1.06 with an overshoot, a jelly wobble, side bubbles pushed out, the title turns yellow, the two
  lower drops drip and let droplets fall (4 runtime droplets);
- a press: 0.93 -> 1.06 -> 1 squish, the key cap sinks (0.22 s) then goes, "SPAWNING..." stamps in, a lime splash;
- kept: the ready punch x1.12, green droplets and the ready sound, the corner number (white to the ready time, then
  lime to the automatic spawn), one request per press, the entrance (the countdown well's landing at 2.0 s).

## Code

| Module | Bytes | Checksum | What |
|---|---|---|---|
| `MatchHud.Screens.SplattedScreenV2` | 93846 | 4147041590 | was 74138 / 1554279036; + Jelly section (lobby motion), JellyView, stepJelly, hover tracking (UiFx StateChanged), grey fade, wide key cap, Inspect().Jelly {Hover, Grey, Drops}. A SpawnButton with a Face still binds as before (Face mode) |

Pushed in three checksum-verified steps (push5 / push6 / push7: the binder, then "drip only while hovered", then the
grey fade direction found by the layout redraw). Parts: `code/parts/` (before: `code/parts_before_spawn/`).

## Specs

| Spec | Bytes | Checksum | Change |
|---|---|---|---|
| `Hud.SplattedScreenV2.spec` | 28793 | 245641894 | was 24536 / 3102139814; the template contract expects the lobby button (Blob, Grey copies, ShineMask, no Face); the key cap goes 0.3 s after a press; + 2 tests: the lobby button's states and motion, and the parked Figma face still binding |

Results: Hud/SplattedScreen 48 / 0 (33 V1 + 15 V2), Hud/DeathFlow 25 / 0, Hud/RespawnGrace 6 / 0, Hud/HudCues 18 / 0,
Equip 120 / 0, UIKit 129 / 0 / 1. Full suite: 6044 passed, 1 failed, 93 skipped (116 s); the 1 is the known Maps/TidewaterPlaza "TestingMap validates".

## Verified
- Smoke test on a copy: waiting = all grey, count 2 white; ready = lime, shine on, SPACE cap (widened), lime count;
  hovered = x1.06, wobble, yellow title, a drop dripping; press = one request, SPAWNING..., squish, cap then gone.
- Layout redraw (`dump_jwait/jready/jhover.lua`, `captures/states_lobby_spawn.png`): found the grey / lime swapped
  (fixed in push7), then grey while waiting, lime once ready, bigger with a yellow title when hovered.
- Studio captures (Studio drawing again; `preview_spawn.lua`, a bound clone in StarterGui, removed after):
  `captures/studio_lobby_spawn_waiting.jpg` (grey jelly, white 2) and `captures/studio_lobby_spawn_ready.jpg` (lime
  jelly, SPACE cap, lime 4); side by side in `captures/studio_lobby_spawn_waiting_ready.jpg`.
- Live playtest: still owed (the user skipped it for now on 2026-10-17).

## Rollback (this change only)
`spawn_swap/undo_lobby_spawn.lua` (2138 bytes / 3914447625; dry run passed): `UI.SplattedScreen` (gui attribute
`Spawn = "Lobby"`) -> `Drafts.SplattedScreen_InkShotLobbySpawn`; `Drafts.SplattedScreen_InkShotFigmaSpawn`
(`Spawn = "Figma"`) -> `UI.SplattedScreen`. The binder then drives the Figma face as before (Face mode); no code change.
`spawn_swap/redo_lobby_spawn.lua` (2139 bytes / 4013678233) puts the lobby button back. The full rollback to the old
death screen is still `rollback.lua` (it moves whichever InkShot screen is live).
