# Live match HUD: code map (WIP place, read 2026-10-14)

This was a read-only pass over Studio `83455a0d…` (place "WIP", Edit mode). Nothing in the place was changed, and no playtest was run.

**Sources:**
- Studio sources were pulled over HTTP to local copies.
- Instance trees were walked with `execute_luau` (reads only).

**What's in this folder:**

| Path | Contents |
|---|---|
| `raw/GameplayHUDScreen.tree.txt` | All 874 nodes of the live HUD template: name, class, Visible, Position, Size, AnchorPoint, ZIndex, Text, attributes and full path. |
| `raw/GameplayHUDScreen.rects_depth3.txt`, `raw/GameplayHUDScreen.rects_all.txt` | Each GuiObject's rect in 1920×1080 design px. They are computed by `tools/rects.py` from Position, Size and AnchorPoint only, ignoring aspect constraints, UIScale and runtime code. |
| `raw/<Screen>.tree.txt` | Full trees of 14 other StarterGui.UI screens. |
| `raw/UI.screens_2levels.txt` | Two levels of every live ScreenGui. |
| `raw/Drafts.children.txt` | The contents of the Drafts folder. |
| `raw/all_scripts.index.tsv` | All 1,368 scripts in the place: path, class, line count and local filename. |
| `src/*.lua` | 68 key scripts, named `Path__To__Module.lua`. |
| `specs/*.lua` | 21 HUD-related specs. |

**How to read paths and numbers:**
- `GameplayScreen.lua:123` means line 123 of `src/StarterPlayer__StarterPlayerScripts__Client__Controllers__UIController__MatchHud__Screens__GameplayScreen.lua`.
- Other modules are cited the same way, by their short name.
- Pixel values are 1080p design px.

**Visibility caveat:** the template's `Visible` flags are not what the player sees. GameplayScreen hides and shows parts per device and state every frame (see §3 and §6). Where this file says "runtime", it was read from code, not seen in a playtest.

---

## 1. `StarterGui.UI.GameplayHUDScreen`

### The ScreenGui

**Properties:** ScreenGui, Enabled=false (it is a template), DisplayOrder 0, IgnoreGuiInset=true, ResetOnSpawn=false, 873 descendants.
- **Runtime:** UiScreens clones it without scripts and sets DisplayOrder from ScreenPolicy: layer Hud = **8** (`UiScreens.ScreenPolicy.lua:60,75`).
- The `Scaler` LocalScript (87 lines) does not run in the clone. UiScale does the same stroke and shadow scaling.

**Attributes:**

| Attribute | Value / meaning |
|---|---|
| `Redesign` | **true**. Gates the 2026-10-11 redesign code: HudMotion, HudKeycaps, scrims, low-health edges, YouRing. |
| `TeamColors` | true. False keeps the authored plate colours. |
| `AmmoCount` | false. No ammo number; the ink gauge is the only ammo display. |
| `DesignWidth` / `DesignHeight` | 1920 / 1080 |
| `FigmaNode` | Group 356 (377:1386) + Gameplay Polishing (475:3263, Group 382 486:470) + GameplayPolishing2.0 (578:413) |
| `RedesignNote` | Free-text note. |
| `TopScale` | "bar 0.68 (numbers 0.90), kill bar 0.77 (text 0.94, faces 0.97)" |

- **`MotionStyle`** is not set, which means "Splat". "Goo" brings back the old jelly motion, and only works without Redesign (`GameplayScreen.lua:968`).
- **`Screen.Crosshair` attributes:** `CrosshairStyle = "Rig"`; "Classic" brings back Reticle + InkTank.

### Top level (computed rects, template Visible)

| Child | Class | Rect (x, y) | Template Vis | Notes |
|---|---|---|---|---|
| `Scaler` | LocalScript | – | – | not run in the clone |
| `Screen` | Frame | full screen, AP .5/.5, Z1 | true | holds everything below; attr `ScoreSpread=24` |
| `Screen.KillFeed` | Frame | 1508–1888, 96–200 (380×104) | true | `Kill1` pill row 380×48 (`FeedStyle=Polishing2`) and `Kill2` (only gives the 8 px step); rows are runtime clones of Kill1 |
| `Screen.ModeLabel` | Frame | 1295–1711, 44–83 | true | `Mode.Text` = "TEAM DEATHMATCH" (runtime: `Catalog.modeName` upper-cased) |
| `Screen.Top` | Frame | 214–1706, 0–380 | true | `GoalLabel` (301–623, 49–79, "FIRST TO 200!" sample), `TopBar` (552–1368, 18–147: `LimeScore` 637–819, `Timer` 850–1068, `MagentaScore` 1100–1281), `Roster` (425–1495, 139–281: 10 cards `LimePlayer1-5`, `MagentaPlayer1-5`, 106×106 each, pitch 107) |
| `Screen.Crosshair` | Frame | 860–1060, 440–640 | true | `Reticle` 72 px, `InkTank` (vertical), `Points`, `AmmoSlot`. With CrosshairStyle Rig the reticle and InkTank are hidden and the CrosshairRig draws at runtime. |
| `Screen.Loadout` | Frame | 1594–1894, 577–960 | true | `Item1Btn` / `Item2Btn` / `Item3Btn` **ImageButtons** 300×130 (Weapon, Well, Keycap "1"/"2"/"3"). Runtime: shown on **touch only** (bottom-centre row). |
| `Screen.Actions` | Frame | 1070–1894, 997–1043 | **false** | `ScoreboardKey` "Scoreboard TAB", `QuickMeleeKey` "Quick Melee F", `ReloadKey` "Reload R". Hidden since 2026-10-08; kept because InkWarning copies `ReloadKey.Keycap`. |
| `Screen.HealthBar` | Frame | **30–581, 1018–1047** (551×29) | true | `Fill` (Gloss), `Flash` (Glow + Core, hidden). Runtime adds `Ghost` and the `Value` HP text. |
| `Screen.ToastSlot` | Frame | 557–1363, 296–341 | true | the toast line (SetToast) |
| `Screen.Minimap` | Frame | **22–278, 665–1004** | true | `Card`, `MapScreen` → `MapClip` (CanvasGroup; the live minimap mounts here), `Gloss`, `Pill` ("MAP"), `Keycap.Key` ("TAB" authored; runtime "M"). Attrs `BarScale=0.7`, `TouchPosition` / `TouchSize`. |
| `Screen.IncomingShot` | Frame | 843–1062, 580–652 | false | look only: `Indicator` arrow (+ `Shine`), copied by DamageArcs |
| `Screen.Countdown` | Frame | 875–1045, 294–464 (Pos) | false | `Ring`, `Number`. The Note says DY 660 / "below crosshair", but Position puts it under the roster (specs pin "under the leaderboard"). **Note vs. Position disagree; the specs follow Position.** |
| `Screen.Callout` | Frame | 667–1253, 309–428 | false | `Pill` (Rim), `Label` (1 Minute / 30 Seconds Left!, QUEST COMPLETE!) |
| `Screen.SpecialPrompt` | Frame | 745–1176, 828–884 | false | `Pill`, `Label` "Special Ability! Press F". `TouchPosition` y 0.680. |
| `Screen.KillBanner` | Frame | 709–1211, 285–452 | false | `Slash`, `Title` (Double Splat …) |
| `Screen.Abilities` | Frame | **729–1191, 918–1066** | true | `Ability1Btn` / `Ability2Btn` / `Ability3Btn` **ImageButtons** (Plate, Icon, KeyHint.Keycap, Cooldown.Shade, Seconds, Lock). `TouchPosition={0.5,0},{0.77,0}`, `TouchSize={0.1983,0},{0.1128,0}`. |
| `Screen.EnemyInkBorder` | Frame | full screen ×1.03 / 1.05, Z0 | false | 9 tiles `TileR?C?` (+ `Shine` NoTint), the death border's art |
| `Screen.EnemyHealthbar` | Frame | 27–487, 1015–1054 | false | look only: Bar (Fill, Ghost, Flash), PlayerName; EnemyBars copies it into BillboardGuis |
| `Screen.KeyBar` | Frame | **1384–1883, 989–1039** | true | `ModeBar` (Shine, Outline), `GrenadeShortcut.GrenadeKey` ("Grenade" + cap "G"), `LeaderboardShortcut.LeaderboardKey` ("Leaderboard" + cap "TAB") |
| `Screen.WeaponPanel` | Frame | **1564–1884, 657–975** | true | `Highlight` (Plate 102×320 rotated −90°, `GunName` "Ink AK"); `Slot1` / `Slot2` / `Slot3` 320×102 at y 657 / 765 / 873 (Gun sketch box + Key "1"/"2"/"3") |
| `Screen.Controls` | Frame | **1718–1886, 442–668** | true | rows (46 px tall, caps 46 px, right edge 1886): `LobbyKey` 442–488 ("Lobby" L, + `Hit` **TextButton**), `EmoteKey` 442–488 ("Emote" B), `SettingsKey` 502–548 ("Settings" K), `SlideKey` 562–608 ("Slide" C), `InspectKey` 562–608 ("Inspect" V). Emote and Slide share slots with Lobby and Inspect and are hidden at runtime. |
| `Overlays` | Frame | full screen, **Z0** (behind Screen) | true | `TopScrim` (0–300), `BottomScrim` (860–1080), `LowHealthEdge` (hidden: Left/Right/Top/Bottom red fades) |

The third level (every card, slot, cap) is in `raw/GameplayHUDScreen.rects_depth3.txt` and the full tree in `raw/GameplayHUDScreen.tree.txt`.

**Runtime-only parts** (built by code, never in the template):

| Part | Built by |
|---|---|
| CrosshairRig | `CrosshairRig.lua` |
| Ink gauge | CrosshairRig |
| `InkFx` droplet layer | GameplayScreen / AbilityBar |
| DamageArcs layer | DamageArcs |
| InkWarning label | `InkWarning.lua` copies `Crosshair.Points.Label` |
| HealthBar `Ghost` / `Value` | GameplayScreen |
| Card `Initials` | GameplayScreen |
| Feed rows | GameplayScreen |
| EnemyBars BillboardGuis | EnemyBars, in PlayerGui |
| Touch controls ScreenGui | MobileController |

### Other StarterGui.UI screens seen during a match

DisplayOrder = layer base + Order, from `ScreenPolicy.lua:56-104`. There are 21 registered screens; UiScreens.spec pins 21.

| Screen | DisplayOrder | When | Where on screen (1080p) |
|---|---|---|---|
| `CombatTextScreen` | 9 | with the HUD | `DamageNumbers` 594–646 × 396–541 (follow the enemy at runtime); `PointsFeed` "+Np" list 1290–1634 × 472–608 (right of the crosshair, left of the key column; `TouchPosition` (0.652, 0.517)) |
| `SplattedScreen` | 22 | while splatted (HUD hidden) | `SplatCard` bottom centre 622–1458 × 701–974; `SuperJumpHint` 736–1214 × 990–1040; `Border` full-screen goo frame. RESPAWN NOW is here. |
| `StageMapScreen` | 23 | M held (pad VIEW; touch: tap the map card) | `MapName` top-left (−3–560 × 70–186), `Description` below it, `SuperJumpBar` bottom 405–1520 × 927–1027, `Marker1-3` pins, `Weapons` column right 1596–1896 × 577–977 |
| `LeaderboardQuestsScreen` | 24 | Tab held (keyboard only) | `Leaderboard` panel centre 713–1613 × 190–890; `Quests` panel left 383–683 × 304–776; `Weapons` right 1594–1894 × 577–977 |
| `EquipScreen` | 53 | ~0.55 s after a splat until respawn (EquipController) | full-screen `Board` (temporary native design); keys 1-4 / Q / E / pad X |
| `QuestCompletedScreen` | 55 | own quest completed | `Banner` top centre 630–1291 × 135–229. Covers `GameplayHUDScreen` `Top.TopBar` and `Top.Roster` while shown (attrs CoverScreen / CoverParts). |
| `InkSplatterScreen` | 70 | deploy / respawn wipes | `Splat1-5`, `SplatWipe` (respawn cover in use), `GooWipe` |
| `SettingsScreen` | 57 | K / pad Start / touch SETTINGS | centred panel (frees the cursor) |
| `JudgingScreen`, `ResultsScreen`, `MVPWinnerScreen`, `JudgingMeterScreen`, `Top5PlayersScreen`, `MapVotingScreen` | 47–52 | round end | full-screen results / show |

Kill feed, crosshair, minimap, abilities, health and weapons are all parts of GameplayHUDScreen itself, not separate screens.

---

## 2. The client code that binds the HUD

The full path prefix is `StarterPlayer.StarterPlayerScripts.Client.Controllers.`. Line counts are from the place.

| Module | Lines | Drives | Public API | Data in |
|---|---|---|---|---|
| `UIController` | 388 | creates MatchHud | `ShowCallout`, `SetHudVisible`, `MountMinimap`, `GetMinimapFrame`, `OpenMenu("Settings")` / `CloseMenu`, `ReopenVote`, … | events + replicated state |
| `UIController.MatchHud` | 2704 | Decides which screens show (`MatchHud.wanted`, `:1764`). Binds every match screen (`_bindScreens`, `:640`; the GameplayHUDScreen block is `:683-753`: GameplayScreen, DamageArcs, InkWarning, HudCallouts, AbilityBar, HudKeycaps, EnemyBars). Reads **L** (`_hookLobbyKey` `:1014`) and **Tab** (`boardHeld` `:1847-1860`). Death / respawn flow; intro / reland cues (`stepRedesign` `:2113`); `Step` `:2173`. | `new(options)`, `SetVisible`, `ShowCallout`, `TryRespawnNow`, `PressLobby`, `MountMinimap`, `GetMinimapFrame`, `IsResultsShowing`, `GetResultsButtons`, `ReopenVote`, `IsVoteClosed`, `SetSource`, `SetDeviceOverride`, `SetPreviewMap`, `SetPreviewBoard`, `SetFrozen`, `PreviewPolish`, `Inspect`, `Destroy` (header `:97-103`) | Store (via Bindings); options.Input (InputController `GetDevice` / `IsDown`), options.Weapon (WeaponController: `SwitchSlot`, `GetPredictedInk`, `LocalShot`, `InspectChanged`, …), options.Net (`RequestLeaveMatch`, `BombEvent`), Camera, Movement, Visuals |
| `…MatchHud.Bindings` | 388 | the one adapter replicated data → Store | `Bindings.live`, `Bindings.preview`, `Bindings.Events` | combatant record attributes (`Keys.CombatantAttributes`), Teams / PaintOwners, `Keys.MatchAttributes`, player attrs (`CombatantId`, `Deployed`, `LoadoutIndex`); remotes `MatchStateChanged`, `MatchScoreUpdated`, `MatchResults`, `CombatFeedback`, `CombatantEliminated`, `DamageTaken`, `RewardGranted`, `PlayerDataSync`, `RotationStateChanged`, `Notify` (`Bindings.lua:50-61`) |
| `…MatchHud.Store` | 593 | pure data | `Combatant` type (`Store.lua:30-66`: HP, MaxHP (default 200), Ink, Kills, Deaths, Assists, SpecialCharge / Ready / LockedUntil, ActiveSlot, Ammo, MagSize, Reloading, Weapons[1-3], AvatarUserId, TitleId …) | Bindings |
| `…MatchHud.Screens.GameplayScreen` | 5281 | **The GameplayHUDScreen binder:** ModeLabel, Goal, TopBar scores + timer, Roster (top-10 kill bar), KillFeed, Crosshair / gauge (+ CrosshairRig), Loadout (touch slot row), WeaponPanel, KeyBar, Controls, HealthBar, Minimap card, EnemyInkBorder, Overlays (scrims, low-health edges), device layouts | `new(Options)` (Options `:176-186`: Gui, Store, SwitchSlot, PredictedInk, Reticle, Move, Lobby, Motion); `Step(frame)` `:5021`, `Reset` `:5053`, `Inspect` `:5124`, `Destroy` `:5247`, `SetMapOpen` `:3157`, `SetToast` `:3176`, `SetInspecting` `:3198`, `SetLobby` `:3222`, `MountMinimap` `:3239`, `GetMinimapFrame`, `ShowPoints` `:3266`, `OnElimination` `:2505`, `OnShot` / `OnHit` / `OnSplat` / `OnGrenade` `:4975-5020`, plus pure helpers (`healthColor`, `lowHealthAlpha`, `hpNumberLook`, `goalText`, `remaining`, `feedGroup`, `mapKeyText`, `slotWeapon`, …) | the Store every frame; options callbacks; KeyHints; InputConfig (the Map key); WeaponIcon; Catalog |
| `…MatchHud.Screens.HudCallouts` | 1548 | `KillBanner`, `Countdown`, `Callout`, `SpecialPrompt` | `new(root)`, `Banner`, `Notify`, `TimeCallout`, `QuestComplete` / `QuestCount` / `QuestDone`, `Step(frame, state)`, `Reset`, `Inspect`, `Destroy` | MatchHud (KillFeats, time left, SpecialReady), QuestEvents |
| `…MatchHud.Screens.AbilityBar` | 723 | `Abilities.Ability1-3Btn`: slot 1 = the loadout's Special (charge, 5 s lock countdown, key cap), slots 2-3 placeholders (countdown after each spawn, then "ready") | `new(gui, {Motion})`, `Step`, `Reset`, `Inspect`, `Destroy`; pure `slotScale` / `keyScale` / `secondsScale` | StepInfo from MatchHud (record SpecialCharge / Ready / LockedUntil, SpecialConfig.Lock.Seconds = 5) |
| `…MatchHud.HudMotion` | 403 | presence timeline (intro / reland poses), shines | `new`, `Intro(at)`, `Reland(at)`, `Clear`, `Pose`, `Pour`, `Slide`, `Since`, `Busy`; pure `stamp` / `punch` / `press` / `kick`; `Shine.new` | MatchHud cues |
| `…MatchHud.HudKeycaps` | 464 | key caps sink while their key is held (7 caps, `HudKeycaps.lua:62-70`) | `new(root, opts)`, `Press`, `Release`, `Step`, `Rest`, `Rebind`, `Inspect`, `Destroy` | UserInputService + InputConfig keys; fallbacks L, K / Start, Tab |
| `…MatchHud.KeyHints` | 61 | key-cap text per device | `text(action, device)`, `isBound` | Glyphs / InputConfig; fallback table `KeyHints.lua:21-31` |
| `…MatchHud.Screens.CrosshairRig` | 932 | per-class crosshair + horizontal ink gauge + squid tilt inside `Crosshair` | `Sim`, render API (see file) | GameplayScreen (`SetGauge` …), CrosshairConfig |
| `…MatchHud.Screens.EnemyBars` | 716 | world health bars over enemies (aimed / hurt) and hurt teammates | `new(options)`, `Step`, … | Store + CharacterVisualController attachments |
| `…MatchHud.Screens.DamageArcs` | 525 | damage-direction arrows around the crosshair (IncomingShot.Indicator copies) | `new(root, {Indicator})`, `OnDamage`, `Step` | `DamageTaken` |
| `…MatchHud.Screens.InkWarning` | 204 | "NO INK" / "RELOAD [R]" right of the crosshair. LOW INK has had no text since 2026-10-12 (`InkWarningModel.lua:50`). | `new(root)`, `Show`, `SetVisible` | InkWarningModel |
| `…MatchHud.Screens.CombatTextScreen` | 1662 | damage numbers + points feed (CombatTextScreen) | – | CombatFeedback, eliminations, rewards |
| `…MatchHud.Screens.LeaderboardScreen` | 654 | Tab board (LeaderboardQuestsScreen) | – | Store |
| `…MatchHud.Screens.SplattedScreen` / `StageMapScreen` | 2248 / 870 | death screen / map overlay | – | – |
| `…MatchHud.RespawnFlow` / `DeathCam` | 301 / 288 | respawn wipe, spectate | – | – |
| `…MatchHud.Ui`, `…WeaponIcon` | 159 / 284 | helpers (find, setText, headshot, scaleOf; gun sketch icons) | – | – |
| `UiScreens` (+ `ScreenPolicy` 169, `OpenWipe` 278, `Transitions` 303) | 800 | clones templates, show / hide transitions, DisplayOrder, cursor freeing | `WaitFor`, `Show`, … | – |
| `MobileController` (+ `TouchLayout` 378, `TouchView` 476, `TouchRouter` 375, `HudGeometry` 104) | 992 | touch controls | none public | InputController virtual API, the HUD's ModeLabel / Minimap rects |

**Search notes:**
- No modules exist named `MatchHudController`, `Roster`, `WeaponList` or `GunList`. The roster is GameplayScreen's kill bar (`_stepBar` `:1581`, `drawCard` `:1510`, `buildCard` `:688`, ranking `Models.KillBarModel`, 115 lines). The gun list is GameplayScreen's WeaponPanel (`_stepPanel` `:3327`).
- No live module named `HudScreens` exists; that name belongs only to the spec `Tests/Hud/HudScreens.spec`.

---

## 3. What each HUD piece shows today, and from where

### a. Top bar

**Team scores (`Top.TopBar`)**
- The viewer's team is always on the left (`LimeScore`) and the other team on the right (`MagentaScore`) (`_stepScores` `:1428`).
- The number is `Store.Match.TeamScores[team]`, from `MatchScoreUpdated` / match attributes.
- Plates are painted in team ink when TeamColors is set. The leader gets a glow, and a point punches the whole box ×1.12 with an ink burst and droplets ("Splat" motion, `stepSide` `:1386`).

**Timer (`TopBar.Timer.Time`)**
- Shows m:ss from `RotationState.RoundEndsAt` (else `MatchEndsAt`); see `remaining` `:1441` and `_stepTimer` `:1464`.
- Colours: yellow in the last minute, red in the final 10 s, pink (255,120,130) from 3 s with Redesign. A "+" prefix shows in overtime.
- Redesign: the number stamps each second, and 1:00 / 0:30 punch the clock.

**Mode label (`ModeLabel.Mode`)**
- Shows `Catalog.modeName(modeId)` upper-cased, e.g. **"TEAM DEATHMATCH"**.
- **No team-size text such as "5v5" exists anywhere.**

**Goal label (`Top.GoalLabel.Goal`)**
- Shows `"First to N!"`, upper-cased because the template is authored in capitals: "FIRST TO 100!" for TDM.
- N comes from `Match.ScoreLimit`, else `RotationConfig.Modes`. TDM is ScoreLimit 100 and Duration 600 s; CTF is 10 / 600 s (`RotationConfig.lua:76-77`).

**Roster (`Top.Roster`, 10 cards)**
- It is a **top-10 kill bar across BOTH teams**, not a per-team roster (`KillBarModel`): ranked by kills, then fewer deaths, more assists, name.
- Despite the card names `LimePlayer1-5` / `MagentaPlayer1-5`, the cards move to their rank's slot.
- If the viewer ranks below #10, slot 10 shows them with their real rank ("#16").

Each card shows:
- **avatar headshot**, in the `Weapon` image re-purposed as a round photo over the `Well`. The source is `AvatarUserId`, else `UserId`, else initials (`drawCard` `:1535-1576`).
- **rank** `#n` (top-left).
- **kills** as the "score" under the card. The viewer's rank and kills are yellow.
- the blob tinted in **that player's team ink**.

What the cards do **not** show:
- **There are no HP bars on the cards, for teammates or enemies.**
- Health of others shows only as world billboards (EnemyBars):
  - enemies: while aimed at (lingers 1.2 s) or for 4 s after losing HP; max 8, within 150 studs, hidden behind walls.
  - teammates: while below 99.5 % HP, in the player's health colours; max 9 (`EnemyBars.lua:96-105`, header `:26-36`).

**Splatted card state**
- Redesign R3a: the card greys to (118,116,132) with mix 0.9 in 0.25 s, and an X stamps in from ×1.8 with 4 droplets in the splatter's ink (`GameplayScreen.lua:1796-1803`, `stepX` `:2102`).
- The colour comes back in 0.3 s with a ×1.14 punch.
- The viewer's own card has a white `YouRing` (×1.08). A kill punches the killer's card ×1.18 with droplets.

### b. Player health (`Screen.HealthBar`, bottom-left, 30–581 × 1018–1047)

**Values and text**
- **Max HP 200**, every mode (`PlayerConfig.Health.Max`, `PlayerConfig.lua:20-27`; regen after 1.3 s at 44 HP/s, 120 HP/s submerged).
- The Store defaults MaxHP to 200 (`Store.lua:189,246`).
- The fill width is HP / MaxHP, eased (`_stepHealth` `:3530-3630`).
- **Number text:** the runtime `HealthBar.Value` shows the integer HP (e.g. "128"). It sits right-aligned inside the bar, white at 25 % transparency, with no stroke or shadow (`:1240-1270`, `HealthTextSize 0.13×0.86`).

**Colours** (`HEALTH_STOPS` `:120-127`, `healthColor` `:654`)

| Health | Colour |
|---|---|
| 100 % | green (96,226,118) |
| 80 % | lime (170,232,84) |
| 60 % | yellow (250,214,64) |
| 40 % | orange (255,150,44) |
| 20 % | red-orange (244,78,52) |
| 0 % | red (226,40,66) |

**On a hit**
- A near-white `Ghost` holds the lost part for 0.35 s, then catches up.
- `Flash` (a hit line at the fill's edge) fades over 0.45 s.
- Redesign: the HP number flashes red and pops ×1.12 for 0.3 s.
- A heal of 10 % MaxHP or more sweeps one shine along the fill.

**Low / critical health (≤ 30 %)** (`HP_LOW = 0.3`, `:3838-3845`)
- The fill brightens toward white by 0–0.2 at 8 rad/s.
- The HP number pulses ×1–×1.06 at 7.5 rad/s, tinted pink (255,150,160) and opaque.
- `Overlays.LowHealthEdge` red edges (Left/Right/Top/Bottom) pulse. Their opacity is `(0.32 + 0.22·depth)·(0.75 + 0.25·pulse)`, deeper as HP drops (`lowHealthAlpha` `:4243`). They are hidden above 30 % and while splatted.
- **There is no "CRITICAL HEALTH" text anywhere in the code.**

### c. Player avatar in the bottom-left

- **None.** The bottom-left holds the **minimap card** (22–278 × 665–1004) above the health bar.
- Headshots appear only on the top kill-bar cards (and the Tab leaderboard / results).

### d. Weapon slots

**Slots and keys**
- There are **3 slots**: 1 Primary, 2 Secondary, 3 Utility (`WeaponSlots.lua`). The spec sample loadout is InkAK / InkPistol / InkGrenade.
- The Utility slot holds a throwable (the Ink Grenade).
- **There is no 4th weapon slot.** "Ability" is a separate bar.

| Input | Keyboard / mouse | Pad | Touch |
|---|---|---|---|
| Pick a slot | **1 / 2 / 3** | d-pad Left / Up / Right | tap the slot row |
| Cycle slots | mouse wheel (≥ 0.08 s per step) | **LB / RB** | – |

- The keyboard / pad bindings are in `InputConfig.lua:204-247`.
- The input flows `InputController.SlotPressed` / `SlotCyclePressed` → `WeaponController` → `RequestSwitchSlot`.
- Clicking a `Loadout.ItemNBtn` calls `MatchHud._switchSlot` (`MatchHud.lua:882`) → `WeaponController:SwitchSlot`.
- **Key 4** is not a weapon slot. It is `SuperJump4` while the map is held, and quick loadout 4 on the Equip frame while splatted.

**PC / console display (`WeaponPanel`, 1564–1884 × 657–975)**
- Every gun is listed as a white sketch (`WeaponIcon` "Sketch") with its key on the right ("1"/"2"/"3" keyboard, arrows on pad).
- The gun in hand is white at full size, with the dark `Highlight.Plate` behind it and its **name underneath** (`Highlight.GunName`, FredokaOne, `Catalog.weapon(id).Name`, e.g. "Ink AK").
- The others are white at 62 % (Redesign) and ×0.85 scale.
- On a switch:
  - the plate slides (0.2 s Quint);
  - the name stamps in from ×1.3;
  - one shine crosses the plate;
  - the slot key flashes yellow for 0.5 s.
- The code is `_stepPanel` `:3327-3409`, `_aimSwitch` `:4837`.
- The old `Loadout` column is hidden on PC / console (`_showParts` `:3741`).

**Touch display:** the `Loadout` Item1-3 buttons become a tappable row at the bottom centre: AnchorPoint (0.5,1) at (0.5,0.99), slots ×1.25 (`_stepDevice` `:3709-3719`, `_layoutLoadout` `:3767`).

**Ammo / ink**
- `AmmoCount = false`, so there is no number. The CrosshairRig horizontal ink gauge under the crosshair shows the magazine (or ink share), the refill rise and the low pulse.
- With the rig there is no "RELOADING" text and no reload bar (2026-10-12, `:3122`).
- InkWarning shows "NO INK" (red) or "RELOAD" + key cap. LOW INK has no text.

**Grenade (G)**
- `SubWeapon` = **G** / pad **B** / touch BOMB: a hold-to-aim, release-to-throw quick grenade (`InputConfig.lua:91-98`).
- Shown on `KeyBar` "Grenade [G]". It greys out (to 42 %) while the ink can't pay (InkCost 50), and punches on a throw (BombEvent "Thrown").

**Ability keys**
- **F / Q** (pad **Y / R3**, touch SPECIAL) = `Special` (`InputConfig.lua:99-105`), shown on `Abilities.Ability1Btn` (key cap from KeyHints). It is locked 5 s after each spawn and use (SpecialConfig.Lock.Seconds).
- **Ability2Btn and Ability3Btn have no key and no function**: they are placeholders that count down after spawn and then look "ready".

### e. Key hints and buttons on screen today (PC)

| Hint | Where | Runtime | Clickable? | What the key does |
|---|---|---|---|---|
| **Lobby [L]** | Controls row 442–488 | shown on keyboard only (`KeyHints` Lobby: K/M "L", pad "") | **Yes**: `Controls.LobbyKey.Hit` TextButton → `options.Lobby` → `MatchHud:PressLobby` (`GameplayScreen.lua:1346-1357`, `MatchHud.lua:1168`) | L (UserInputService, `MatchHud.lua:1014-1027`) sends `RequestLeaveMatch` at once. The server refuses "InCombat" for 5 s after a hit (`RotationService QUIT_COMBAT_LOCK = 5`). The row shows "Leaving…" / "In combat" (LobbyLeave model). |
| **Settings [K]** | 502–548 | shown on keyboard and pad (pad cap "MENU") | **No** (no button in the row) | K / pad Start → `LobbyController.InputRouting` "Settings" → `UIController:OpenMenu("Settings")` (SettingsScreen, DisplayOrder 57), in the lobby and in a round (`InputRouting.lua:9,38,56-58`; `LobbyController.lua:2061`) |
| **Inspect [V]** | 562–608 | shown where Inspect has a key (V; pad d-pad Down) | **No** on PC; touch has an INSPECT button | V → `InputConfig` Inspect → `WeaponController` gun inspect (InspectGate rules); the cap bumps on start (`SetInspecting`) |
| Emote [B] | template only | **hidden** (`GameplayScreen.lua:1335-1340`, "not implemented") | – | B is unbound |
| Slide [C] | template only | **hidden** | – | C is unbound in matches |
| **Grenade [G]** | KeyBar 1406–1576 | PC / pad (pad cap = B glyph) | No (Frame) | throws the grenade (see 3d) |
| **Leaderboard [TAB]** | KeyBar 1606–1862 | keyboard only (hidden on pad: Scoreboard pad key "") | No | **hold** Tab → LeaderboardQuestsScreen (`MatchHud.boardHeld`), not while the map is open |
| MAP [M] cap on the minimap card | 86–218 × 676–711 | key from `mapKeyText`: "M" (Tab is no longer Map), pad "VIEW", none on touch | Card is tappable on **touch only** (MobileController MAP target, toggle) | hold M → StageMapScreen |
| Ability1 F cap | Abilities | not on touch | **No**: ImageButtons, `Selectable=false`, no Activated handler (`AbilityBar.lua:543`) | F / Q use the special |
| Weapon slot keys 1/2/3 | WeaponPanel | PC / pad | No (Frames) | switch slot |
| Hidden `Actions` row: Scoreboard TAB, **Quick Melee F**, **Reload R** | – | hidden (`Visible=false`) | – | – |

**Cursor caveat (inferred, not playtested):** in the Gameplay input context the mouse is locked to the centre with the cursor hidden (`InputController.lua` header). So on PC the Lobby row's click only matters while something frees the cursor; the L key is the real path.

---

## 4. Input: every bound action

**Source:** `ReplicatedStorage.Shared.Config.InputConfig` (423 lines).
- ContextActionService priority 3000.
- Contexts are at `:296-363`. **Gameplay** enables everything except SuperJump. **Map** (while M is held) disables Look, Fire, SubWeapon, Slot, Zoom and Inspect, and enables SuperJump.

| Action (line) | Kind | Keyboard / mouse | Gamepad | Touch (TouchConfig / MobileController) |
|---|---|---|---|---|
| Fire (`:68`) | Hold | MouseButton1 | RT (trigger) | FIRE button (180 u, bottom-right −266,−120) |
| Squid (`:76`) | Hold | LeftShift / RightShift | LT | SQUID (130 u, −441,−95) |
| Jump (`:84`) | Press | Space | A | JUMP (130 u, −91,−95) |
| SubWeapon (`:94`) | Hold | **G** | **B** | BOMB (116 u, −441,−245) |
| Special (`:101`) | Press | **F, Q** | **Y, R3** | SPECIAL (116 u, −91,−245) |
| Map (`:108`) | Hold | **M** (Tab removed 2026-10-10) | View / Select | tap the minimap card (toggle) |
| SuperJump1-3 (`:120-136`) | Press | 1 / 2 / 3 (Map context only) | d-pad L / U / R | map UI pins |
| SuperJump4-9 (`:144-184`) | Press | 4-9 (Map context) | – | map UI |
| SuperJump0 (`:193`) | Press | 0 (base) | d-pad Down | map UI |
| Slot1-3 (`:204-222`) | Press | **1 / 2 / 3** | d-pad L / U / R | HUD slot row |
| SlotNext / SlotPrevious (`:231-240`) | Press | mouse wheel down / up (`WheelCyclesSlots`, 0.08 s) | **RB / LB** | – |
| Reload (`:249`) | Press | **R** | **X** | RELOAD (84 u, −200,−272) |
| Zoom (`:259`) | Hold | MouseButton2 | L3 click (toggle) | ZOOM (84 u, −330,−272, toggle) |
| Inspect (`:271`) | Press | **V** | d-pad Down (Gameplay only) | INSPECT button (112 px, after SETTINGS) |
| Move | – | WASD + arrows (`MOVE_KEYS` `:280-289`) | left stick | dynamic stick (left half) |
| Look | – | mouse | right stick | right-side drag |

**Keys read outside InputConfig:**

| Key | Read by | What it does |
|---|---|---|
| **L** | MatchHud | leave the match to the lobby |
| **Tab** (hold) | MatchHud | leaderboard |
| **K** / pad Start | LobbyController.InputRouting | settings panel, in a round too |
| `\` | AdminController | admin bar |
| 1-4, Q / E, pad X, Backspace / B | EquipController (`EquipController.lua:285-336`) | only while the Equip frame is open (after a splat or at the lobby's SPAWN) |
| Map-open clicks / pad A | MapController | pick a Super Jump pin |

Lobby-only keys (inactive in a match):
- F = Deploy, Q / E = tabs, R = Skin cycle.
- The old Menus' **P** pause and **C** cancel are bound only outside settings-only mode, and the live game runs Menus in settings-only mode (`Menus.lua:825,1585`; `LobbyController.lua:25-26`).

### The keys asked about

| Key | Exists? | What it does today |
|---|---|---|
| **Emote (B)** | **No.** No emote system and no B binding. | Puppet "emotes" are only `"None" \| "Victory" \| "Defeat"` poses for display puppets (results show / lobby; `KidPoser.lua:33`). The HUD row is hidden. |
| **Settings (K)** | **Yes** | K / pad Start opens the SETTINGS panel in the lobby and in a round. Touch has a SETTINGS gear. The HUD row is a hint only, not clickable. |
| **Slide (C)** | **No.** No slide mechanic. | C is bound only by the old Menus' queue-cancel (inactive). The HUD row is hidden. |
| **Inspect (V)** | **Yes** | Gun inspect (WeaponController + InspectGate; Gameplay context, not while the map is held). Pad d-pad Down; touch INSPECT button. |
| **Scoreboard / Leaderboard (Tab)** | **Yes** (keyboard only, hold) | Shows LeaderboardQuestsScreen (players per team + Quests panel). No pad or touch path. It is not an InputConfig action. |
| **Reload (R)** | **Yes** | See §5. Pad X, touch RELOAD. The HUD hint is hidden on PC. |
| **Quick Melee (F)** | **No melee.** | **F is Special** (with Q). "Quick Melee F" exists only in the hidden `Actions.QuickMeleeKey`; GameplayPolishing2.0 renamed the bar's melee shortcut to Grenade G. (Bots have an unrelated "Melee" flag for Roller archetypes.) |
| **Slots 1 / 2 / 3** | **Yes** | Primary / Secondary / Utility. In the map they pick Super Jump targets instead. |
| **Slot 4** | **No 4th slot** | 4 = SuperJump4 (map held), or quick loadout 4 on the Equip frame. |
| **Lobby (L)** | **Yes** | Leave to the lobby (one press; InCombat lock of 5 s). Keyboard only. |
| **Map (M)** | **Yes** (hold) | StageMapScreen + Super Jump pins. Pad View; touch taps the card. |
| **Grenade (G)** | **Yes** | Quick grenade (hold aim, release throw). Pad B; touch BOMB. Costs 50 ink, unlimited. |

---

## 5. Reload

**Magazines:** guns have a `Magazine = { Size, ReloadTime, InkPerRound }` (`Magazine.lua`). The rules are shared by server (`WeaponService`) and client prediction (`ArsenalPredictor`), from `Shared.Weapons.Arsenal` (353 lines).

**R / pad X / touch RELOAD**
- Path: `InputController.ReloadPressed` → `WeaponController:Reload()` (`WeaponController.lua:1791,1990`) → `RequestReload`.
- A reload may start for the active slot when something is missing and the tank holds one round's ink.
- It completes after ReloadTime and adds `min(missing, ink / InkPerRound)` rounds (`Arsenal.lua:16-19`).

**Automatic refills**
- **An emptied magazine reloads automatically** after `Magazine.AutoReloadDelay`, and firing with an empty magazine clicks and reloads (`WeaponController.lua:36-45`).
- **Idle top-up of a part-used magazine:** the old version (2026-10-08, `IDLE_TOP_UP`) was removed 2026-10-11 ("no idle reload").
- **2026-10-12, `Arsenal.TopUp`:** once the gun in hand has fired and then not fired for **0.5 s** (`Arsenal.TopUpDelay`), it gains one round every `ReloadTime / Size` s, each paid with InkPerRound ink.
  - It has no reload state and no "RELOADING" text; a shot stops it.
  - A gun switched into hand keeps its rounds until it fires again.
  - The server runs it every Heartbeat (`WeaponService.lua:84-85,1690`).
  - So in practice the gun in hand refills itself shortly after you stop shooting, and R mostly matters for a gun you just switched to.

**On screen:**
- The ink gauge under the crosshair rises.
- InkWarning shows "RELOAD [R]" when the magazine is empty but ink remains, and "NO INK" when nothing can be fired or reloaded.
- The "Reload R" hint row is hidden on PC since 2026-10-08.

---

## 6. Touch / mobile and gamepad

**Device detection:** `InputController:GetDevice()` → MatchHud `_readDevice` (`MatchHud.lua:1814`) → `GameplayScreen._stepDevice` (`:3632-3721`).

**On touch, GameplayScreen hides:**
- `Controls` (all key rows);
- `KeyBar`;
- `WeaponPanel`;
- `Actions`;
- the slot key caps, the special's key cap and the map card's key cap.

**On touch, parts move** (by their `TouchPosition` / `TouchSize` attributes):

| Part | Touch place (1080p) |
|---|---|
| `Minimap` card | top-left (centre (113.5, 228.5), 179×237: about x 24–203, y 110–347) |
| `Abilities` | centre (960, 832), 381×122 |
| `SpecialPrompt` | centre y 735 |
| `Loadout` row | bottom centre (anchor 0.5,1 at y 0.99), the tappable weapon slots |
| CombatTextScreen `PointsFeed` | (0.652, 0.517) |

**Touch controls** (MobileController, own ScreenGui at DisplayOrder ~7; `TouchConfig.lua`)
- Units are design units × touch scale, clamped 0.35–0.72, anchored to the bottom-right.

| Button | Size (u) | Offset from bottom-right |
|---|---|---|
| FIRE | 180 | −266,−120 |
| SQUID | 130 | −441,−95 |
| JUMP | 130 | −91,−95 |
| BOMB | 116 | −441,−245 |
| SPECIAL | 116 | −91,−245 |
| RELOAD | 84 | −200,−272 |
| ZOOM | 84 | −330,−272 |

- Move: a dynamic stick on the left half (rest hint at 340,−200 from the bottom-left).
- Look: drag on the right side.
- MAP is the minimap card (tap toggles).
- **SETTINGS** gear (112 px) and **INSPECT** (112 px) sit beside / below the map card.
- While splatted, only MAP stays.
- **No touch Lobby, Leaderboard or Emote.**
- Pinned by `Tests/CrossPlatform/TouchLayout.spec`.

**Gamepad prompts** (`KeyHints` + `Shared.Input.Glyphs`; Xbox / PlayStation styles)

| Prompt | Shows |
|---|---|
| Settings cap | "MENU" (Start) |
| Inspect | d-pad Down glyph |
| Grenade | B / Circle |
| Map | VIEW |
| Special | Y / Triangle |
| Slot keys on the plate | d-pad arrows (← ↑ →) |
| Leaderboard shortcut | **hidden** (no pad key) |
| Lobby row | **hidden** (no pad key) |

Gamepad uses the same PC layout (WeaponPanel, KeyBar, Controls).

---

## 7. HUD motion today

**Kit:** `Client.UI.InkSplat` (447 lines): ink-splat motion, `InkSplat.TimeScale = 4` (everything decorative plays at 1/4 speed).

| Preset | From | Peak | Hit (s) | Settle (s) | Turn |
|---|---|---|---|---|---|
| Splat | 0.2 | 1.12 | 0.09 | 0.14 | 24° |
| Panel | 0.6 | 1.04 | 0.1 | 0.14 | 4° |
| Stamp | 1.6 | 0.96 | 0.08 | 0.1 | 6° |
| Dot | 0 | 1.15 | 0.06 | 0.08 | – |
| Wipe | 0.3 | 1.06 | – | – | – |

The times are plan seconds, ×4 real (`InkSplat.lua:31-44`).

**Intro (match start)**
- `HudMotion:Intro` starts when the HUD appears: after the deploy wipe's hole opens (≤ 3 s wait), else 0.35 s after the show (`MatchHud REDESIGN` `:206-212`).
- Order, in real seconds (`HudMotion.lua:63-86`):
  1. Timer (0)
  2. Scores (0.16)
  3. Goal / Mode (0.34)
  4. kill-bar cards from the middle out (0.4 + order × 0.05)
  5. Feed (0.5)
  6. Health (0.56, then the fill pours in from empty and the number counts up)
  7. Ability1 (0.64)
  8. Weapons (0.7, slides in 400 px from the right)
  9. Ability2 / 3
  10. KeyBar / AbilityKey (0.86)
  11. Key rows 1-3 (0.92–1.08)
  12. Map (0.96)
  13. Reticle (1.22)
  14. MapPill (1.26)
- IntroLength is about 3.0 s (computed: the last landing ≈ 2.04 s + pour 0.95 s).

**Respawn**
- The SplatWipe respawn cover (InkSplatterScreen) runs first.
- Then `HudMotion:Reland`: only the player's own parts (Reticle, Health 0; Weapons 0.1; Ability1 0.16; KeyBar 0.22; Ability2 0.26; Ability3 0.35; AbilityKey 0.4). RelandLength is about 2.0 s.

**Kill**
- `OnSplat`: the reticle pops ×1.26 and flashes red for 0.42 s.
- The killer's card punches ×1.18 with droplets in their ink.
- The team score box punches ×1.12 with an ink burst and droplets.
- A new feed pill slides in on springs (rate 14/s) and gets one shine.
- `HudCallouts` kill banner (Double / Triple / Multi Splat, Revenge, Shutdown …) lands as a splat, the title stamps, it holds, then dries.
- The points feed "+Np" plays on CombatTextScreen.

**Hits**
- `OnShot`: reticle ×1.07 for 0.09 s.
- `OnHit`: ×1.16 for 0.16 s (×1.22 heavy, i.e. a head hit or ≥ 60 damage), with a white flash.
- These play in real time, not at 1/4 speed.

**Low HP:** fill glow, HP number pulse and LowHealthEdge pulse (see 3b).

**Gun switch:** plate slide 0.2 s, name stamp ×1.3, plate shine, key flash yellow 0.5 s (see 3d).

**Grenade:** KeyBar "Grenade" greys out in 0.25 s while the ink can't pay, comes back with a ×1.14 punch, and a throw punches it ×1.12.

**Special:**
- Ready: the icon turns white, a ×1.12 punch, a shine, 5 droplets, and the F cap pops ×1.18.
- Use: a press (0.93 → 1.06 → 1) with an ink burst.
- Lock: the seconds stamp from ×1.45.
- `SpecialPrompt` "Special Ability! Press F" lands as a panel and shines every 2 s.

**Clock and call-outs:**
- The clock warms over the last 30 s, and its number stamps each second in the last 10.
- The Countdown ring (last 10 s) punches ×1.1 per second and turns red from 3.
- "1 Minute Left!" / "30 Seconds Left!" call-outs.

**Other motion:**
- **Key caps:** they sink 2.5 px into their shadow while held (down 0.04 s, back 0.12 s).
- **Enemy-ink border:** lands ×1.3 → 1 over 0.16 × 4 s while standing in enemy ink, and fades out over 0.6 s.
- **Scrims:** step aside while the map is open.

**Reduced motion** is ignored game-wide (`UiFx.HonorReducedMotion = false` attribute on `Client.UI.UiFx`).

---

## 8. Feature switches and backups

| Switch | Where | Effect |
|---|---|---|
| `Redesign` (true) | GameplayHUDScreen attribute | All 2026-10-11 redesign behaviour (MatchHud passes HudMotion / HudKeycaps only with it). |
| `MotionStyle` (unset = "Splat") | GameplayHUDScreen attr (HudCallouts reads it too) | "Goo" = the old bump / wiggle (only without Redesign in GameplayScreen) |
| `CrosshairStyle` ("Rig") | `Screen.Crosshair` attr | "Classic" = the old Reticle + vertical InkTank, no rig |
| `TeamColors` (true) | screen attr | false = authored colours |
| `AmmoCount` (false) | screen attr | true = the "9 \| 62" ammo text |
| `FeedStyle` ("Polishing2") | `KillFeed.Kill1` attr | pill feed rows |
| `TouchPosition` / `TouchSize` | part attrs | touch layout |
| `HonorReducedMotion` (false) | `Client.UI.UiFx` attr | reduced motion ignored |
| `OpenWipe` `Enabled=true`, `Hold=0.35`, `Style=Full` | `Controllers.UiScreens.OpenWipe` attrs | splat wipe when opening menu frames |
| `Enabled` / `Respawn` / `Join` (true) | `Controllers.EquipController` attrs | Equip frame on respawn / join |
| `InkSplat.TimeScale = 4` | code constant | motion speed |
| `PointsFeed` Motion "Classic" | CombatTextScreen.PointsFeed attr (unset) | old points-feed motion |

**Backups in `StarterGui.UI.Drafts`:**

| Backup | Descendants | What it is |
|---|---|---|
| `GameplayHUDScreen_Group307` | 526 | HUD before 2026-10-04 |
| `GameplayHUDScreen_Group353` | 425 | |
| `GameplayHUDScreen_Group356_BigTop` | 534 | |
| `GameplayHUDScreen_Group356_PrePolish` | 535 | |
| `GameplayHUDScreen_PreIcons` | 661 | before killstreak meter removal / ability icons |
| `GameplayHUDScreen_PrePolishing2` | 674 | |
| `GameplayHUDScreen_PreRedesign` | 799 | the HUD just before the 2026-10-11 redesign |

Related backups:
- `Drafts.HudRedesignBackups.Controls_Pills` (117): the pill key column.
- `Drafts.Backups`: `EnemyHealthbar_Video`, `EnemyHealthbar_Figma`, `WeaponPanel_Single` (the single-gun plate), `QuestBannerGlow`.
- Imports: `GameplayPolishing20Screen`, `GameplayPolishingScreen`, `GameplayPolishingScreen2`.

Rollback scripts from earlier work:
- `reference/hud_redesign/code/template/rollback.lua`
- `reference/gameplay_polishing20_live/CHANGES.md` § Roll back

---

## 9. Specs that pin the HUD (copies in `specs/`)

| Spec (ServerStorage.Tests…) | Lines | What it checks about GameplayHUDScreen |
|---|---|---|
| `Hud.HudScreens.spec` | 2245 | **The main binder spec.** It covers: <ul><li>kill bar top-10 with avatars, viewer #16 in slot 10 in yellow;</li><li>mode / goal / scores (viewer's team left) / timer / health / slots;</li><li>**hint states**: Emote, Scoreboard, Reload `(hidden)`; KeyBar Grenade "G", Leaderboard "TAB"; Settings "K"; Inspect "V";</li><li>Inspect row under Settings; Lobby [L] row above Settings;</li><li>score punches, team-ink paint, no wiggle;</li><li>white sketch guns; no killstreak meter; feed rows / pills / springs / `feedGroup`;</li><li>HP number inside the bar and health colours; WeaponPanel list;</li><li>points feed (CombatText), ability countdown, stage map, results, vote.</li></ul> |
| `Hud.HudPolish.spec` | 1244 | KillFeats; countdown / call-outs / prompt; IncomingShot arrows; driven parts hidden + per-device map key + touch parts; gauge; enemy-ink border; health hit effect. **Layout at 1920×1080** (`:757-934`): <ul><li>no overlaps; KillBanner 0.85 × 591×197 centred under Roster (gap 0–8);</li><li>Countdown under Roster (gap 0–10) and in front;</li><li>Callout 586×119 in the banner's slot;</li><li>no `Actions.MapKey`;</li><li>WeaponPanel plate / slots 320×102 with right edge 1884;</li><li>KeyBar right end = plate's, 50 tall, below the plate;</li><li>`Actions` hidden but `ReloadKey.Keycap` kept;</li><li>5-pill feed clears Settings and the plate;</li><li>map bar 187×50 × 0.7;</li><li>every new part anchored 0.5/0.5.</li></ul> Also EnemyBars (enemy / teammate rules). |
| `Hud.HudRedesignTop.spec` | 536 | card grey + X, YouRing, 4 feed rows with Redesign (5 without), lead shine, clock warm / stamp, intro landing of the top, reduced motion |
| `Hud.HudRedesignAim.spec` | 651 | reticle kick / flash, no RELOADING text, enemy border landing, HP number flash, low-health edges at 25 % (hidden at 60 % and when splatted), gun tint 62 %, switch shine / stamp / key flash, grenade grey-out, pill fitting for the Lobby label, scrims under the map, match-start landing. Skips when no Redesign template. |
| `Hud.HudRedesignCallouts.spec` | 592 | call-out / countdown / pill landings, special ready / use / lock motion, presence poses, behaviour without the attribute |
| `Hud.HudMotion.spec` | 311 | intro order and delays, reland, pour / slide, Busy lengths, reduced motion, curves, Shine |
| `Hud.HudCues.spec` | 730 | intro vs reland cues, cover waits, heavy hit, own grenade, HudKeycaps press / depth / caps found on the live screen |
| `Hud.HudOverlays.spec` | 311 | DamageArcs + InkWarning (LOW 25 % / 32 %, NO INK, RELOAD + key) |
| `Hud.HudText.spec` | 114 | timer, goal, slot attributes, health colours, KeyHints per device, no Inspect key on touch |
| `Hud.HudData.spec` | 314 | Store / Bindings; `MatchHud.wanted` (HUD only when deployed in a running round) |
| `Hud.DeathFlow.spec` | 884 | HUD hidden while splatted; respawn swap; late binding |
| `Hud.CrosshairRig.spec` | 752 | rig classes, gauge position, tilt, kicks, hide with the HUD pose |
| `Hud.LobbyLeave.spec` | 159 | one-press leave, InCombat refusal, rate limit |
| `CrossPlatform.TouchLayout.spec` | 628 | touch controls off every HUD zone; MAP column below `ModeLabel` (`>=` on the label's bounds); SETTINGS / INSPECT beside the live map card; sizes |
| `CrossPlatform.Coverage.spec` | 223 | every button action reachable on KB / pad / touch, so **a keyboard-only action can't be added to InputConfig** (why L / Tab / K are read outside it) |
| `UIKit.UiScreens.spec` | 347 | **21 screens** with unique DisplayOrders; HUD < combat text < overlays < menus < results < transition; GameplayHUDScreen order > 7; never frees the cursor for the HUD |
| `UIKit.Contracts.spec` | 343 | `Keys.UiScreens` names and attributes; StarterGui.UI → UITemplates without scripts |
| `UIKit.Integration.UiTemplatesLive.spec` | 117 | live server: the 21 screens moved to `ReplicatedStorage.UITemplates`, none in PlayerGui |
| `Core.Contracts.spec` | 159 | general contracts (no HUD layout) |
| `Quests.QuestToast.spec` / `Quests.QuestBurst.spec` | 406 / 684 | the quest banner covers `Top.TopBar` / `Top.Roster` and puts them back; the HUD call-out timing |

---

## Not confirmed / caveats

1. **No playtest was run (read-only job).** Runtime visibility, texts and positions are read from code, and rects are computed from template Position / Size.
2. `Screen.Countdown`: its `Note` / `DY` (660, "below the crosshair") disagree with its Position (under the roster, y 294–464). The HudPolish spec expects "under the leaderboard".
3. The Lobby row click on PC happens while the Gameplay context locks the mouse. This is inferred from InputController's docs and was not tested.
4. Line counts come from `raw/all_scripts.index.tsv` (newline count + 1). `wc -l` on a copy may show one less.
5. Another session may be editing the place. This map is the state at read time (2026-10-14).
