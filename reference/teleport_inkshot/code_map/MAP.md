# Super Jump map ("Teleporting" / StageMapScreen): code map (WIP place, read 2026-10-16)

**Source: LOCAL MIRRORS ONLY. Roblox Studio was NOT connected** (`list_roblox_studios` returned no studios at 13:55 and
14:06 EDT). Nothing in the place was read live, changed, or playtested. A Studio edit made after a mirror's date is not
seen here; re-check before building. Every map script is byte-identical (md5) in the 10-11 and 10-13 mirrors, and the
StageMapScreen binder also in the 10-14 one, so no session touched them after 10-11.

| Alias | Local file (under `reference/`) | Mirror date |
|---|---|---|
| M13 | `weapons_redesign/code/mirror/<dotted Studio name>.lua` (place mirror, 1345 scripts) | 10-13 20:24 |
| MC / CAM / CUR / MV / PS / TP / JM / MP | M13 `…Client.Controllers.MapController` (+ `.MapCamera`, `.MapCursor`, `.MapView`, `.PinSpread`, `.TargetPins`, `.JumpMarkers`, `.MapProjection`); = `super_jump_all_pins/after/` | 10-11 / 10-13 |
| SMS | M13 `…UIController.MatchHud.Screens.StageMapScreen` (= `gameplay_new/code_map/src/…StageMapScreen.lua`) | 10-14 |
| TPL | `gameplay_new/code_map/raw/StageMapScreen.tree.txt` (dump of the live template) | 10-14 |
| MH / IC / INC / REM / KH | `settings_inkshot/build/rebind/after/` MatchHud, InputConfig, InputController, Remotes, KeyHints; IP = `…/zoom/after/…InputProcessor.lua`; KEYS = `…/rebind/pull/…Shared.Types.Keys.lua` | 10-15 |
| SP / TR / UIS / OW | `settings_inkshot/build/code/mirror/` ScreenPolicy, Transitions, UiScreens.spec, OpenWipe.spec | 10-15 |
| GS / GN / HS / MHint / MOB | `gameplay_new_live/code/` GameplayScreen, GameplayNew, specs/HudScreens.spec, specs/MapHint.spec; `gameplay_new_live/input/after/MobileController.lua` | 10-14 |
| PC / ST / ROT | `gameplay_new/code_map/src/` PlayerConfig, MatchHud.Store, RotationConfig (= M13) | 10-14 |
| SJS / SJM | M13 `ServerScriptService.Server.Services.SuperJumpService` (+ `.SuperJumpModel`) | 10-13 |
| LM / WS2 / SIS | `loadout_inkshot/build/model/LoadoutModel.lua`, `loadout_inkshot/build/lead/code/WeaponsScreenV2.lua`, `settings_inkshot/build/code/new/SettingsInkShot.lua` | 10-15 |

History: `teleporting_live/`, `super_jump_all_pins/`, `teleport_vfx/` CHANGES.md; `teleporting_export/README.md`.

## 1. Opening and closing

- **Keys:** the `Map` action is a **Hold** (`Kind = "Hold"`, no `ToggleOn`): keyboard **M only** (`IC:131-139`),
  gamepad **View** (`ButtonSelect`, glyph "VIEW"). M is rebindable (KeyBinds row "Map", INTERFACE group); Super Jump
  keys 1-9 / 0 stay fixed. **Tab = the leaderboard since 2026-10-10** (MatchHud reads KeyBinds "Leaderboard" itself,
  `MH:1981-1998`); the board can't show while the map is held (`MH:1928`).
- **Touch:** tapping the HUD's minimap card toggles the virtual Map source (`MOB:13`, `:398-403`); a pin pick closes it
  (`MC:502-504` `SetVirtualAction("Map", false)`). While splatted the touch layout keeps only the MAP target (`MOB:9`).
- **Gates:** InputProcessor makes the effective context "Map" while Map is held in Gameplay (`IP:168-178`); MapController
  opens when `IsDown("Map")`, the context isn't Menu / Disabled, the Roblox menu is shut and you have a record
  (`MC:619-631`). MatchHud shows the screen only when "allowed" (deployed, live round, no results / vote):
  `wanted[StageMapScreen] = allowed and mapHeld` (`MH:1897-1931`, `:1913`).
- **Map context** (`IC:368-386`): Move, Squid, Jump, Special (Q), Reload, SuperJump ON; Look, Fire, Sub, Zoom, Slot,
  Inspect, Emote, Slide, Melee OFF. You can still walk / swim while holding M. Mouse unlocked + OS pointer shown
  (`INC:455-473`).
- **Registration:** `Keys.UiScreens.StageMapScreen` (`KEYS:235-264`, 21 names). UiScreens clones the template once
  from `ReplicatedStorage.UITemplates` into PlayerGui (scripts stripped, Enabled=false). MatchHud binds it with
  `StageMapScreen.new(gui, store)` (`MH:927-928`) and steps it only while wanted (`MH:2545-2550`).
- **ScreenPolicy** (`SP:90`): layer Overlay (22) + Order 1 = **DisplayOrder 23**, not exclusive, not modal,
  **FreeCursor**, Transition **Pop**, OpenSound "UiOpen", CloseSound "UiClose", no OpenWipe. Pop = fade + root
  UIScale 0.94→1, 0.24 s in (quadOut) / 0.16 s out to 0.96 (quadIn) (`SP:119-124`, `TR:44-47`, `:127-155`).
  MapController also plays "ui_toggle" on open (`MC:1044-1046`). Neighbours: GameplayHUD 8, SplattedScreen 22,
  LeaderboardQuests 24, MapController's own pin gui **InkTacticalMap = 20** (under this screen), EquipScreen 53.
- **HUD while open** (instant `Visible` flips, no tween): GameplayScreen hides ModeLabel, Top, Crosshair, InkTank,
  Killstreak, Minimap, the toast (`GS:3160-3175`), Controls / Actions / KeyBar (`GS:3744-3766`), the aim scrims
  (`GS:4857`); GameplayNew hides Player (avatar + health), GunSlots, WeaponName (`GN:1309-1328`); MatchHud hides
  DamageArcs, HudCallouts (banner, countdown, call-outs, pill), AbilityBar, EnemyBars, InkWarning (`MH:2432-2530`).
  **Kept:** KillFeed, CombatTextScreen (damage numbers, points feed). EquipScreen hides while the map shows
  (`equip_frame_v2/build/code/EquipController.lua:779`).
- **Death screen** (2026-10-07): SplattedScreen's SetShown is recorded; opening the map fades it out (Fade, no sound)
  and closing fades it back (`MH:902-912`, `MH.splatGate :2006-2017`, `stepSplatGate :2090-2105`). The map's
  Description then counts "Respawn in N" → "Auto respawn in N" (respawn grace) → "Respawning..." (`SMS:719-727`,
  `:357-383`). Death card hint: "Hold [M] to plan a Super Jump" (`gameplay_new/code_map/src/…SplattedScreen.lua:28`).

## 2. Overhead camera (MapController + MapCamera)

- MapController overrides the RENDERED `Camera.CFrame` / `FieldOfView` from a render step at **Camera + 2**, after
  CameraController, which keeps running underneath (`MC:1351`, `MC:759-788`). Only in CameraController mode Follow or
  Spectate (so it also covers the death cam), never Overview / Scripted (`MC:748-751`).
- **Pose:** pitch **1.1 rad (63°)** below the horizon, vertical FOV **30°** telephoto (`CAM:24-25`), looking along
  −Down from behind the viewer's own base.
- **Fit** (`CAM:137-174`): stage box = map bounds (`MapQuery.getBounds`, else paint-surface bounds ±4 studs) × FloorY..RoofY
  = 5 % / 98 % quantiles of geometry + pad tops, roof ≥ floor + 4 (`MC:351-434`, `CAM:240-253`). A 28-step bisection
  on distance (20..8000 studs) keeps all 8 corners inside NDC x ±0.92, y −0.72..0.74, then 4 passes slide the look
  point to centre the box vertically. Cached per layout + aspect. Test Arena measured distance 491 (10-06 playtest).
- **Flip:** `MapProjection.chooseDown` picks the cardinal axis (±X / ±Z) from the map centre toward the own spawn pad
  (`MP:39-52`), so each team sees its own base at the bottom (the other team is turned 180°). Cardinal steps only.
- **Crane** (`CAM:206-234`): factor k += dt/0.42 held, −= dt/0.34 released (`CUR:85-90`, `PC:405-406`), eased by a
  cubic in-out (`CUR:102-109`). Position lerps with the height RISE 0.35·t(1−t) ahead; the look point slides from
  48 studs in front of the gameplay view to the stage; rotation is exact at both ends (blended in the first / last
  15 %); FOV lerps gameplay → 30. The camera's own factor eases OUT during the local Super Jump flight even with M
  still held (`MC:760-766`).
- **Lean toward the cursor** (`CAM:34-37`, `:178-199`): target = ((x/w − 0.5)·2, (y/h − 0.55)·2) clamped to ±1;
  yaw orbit **±0.09 rad (±5.2°)**, pitch **±0.05 rad (±2.9°)** (cursor low → flatter); exponential damping
  **4 /s** (`1 − e^(−4·dt)`, ~0.25 s time constant). No pan of the look point, no zoom. No lean on touch (no cursor).

## 3. Cursor and picking

- **Mouse:** no virtual cursor and no pointer lock: the real pointer (`UserInputService:GetMouseLocation`) is the
  cursor (`MC:875-876`). MapView draws a ring on it (28 px, 20 px and team colour when snapped, shown from k > 0.3)
  (`MV:874-884`, `:947-958`).
- **Gamepad:** a virtual cursor, reset to (0.5, 0.62) of the screen on each open, moved by the right stick at
  **0.75 screens/s**, radial dead zone 0.15, clamped to 2-98 % x / 4-96 % y (`CUR:47-63`, `PC:411-415`).
  **A** picks the hovered pin; the d-pad picks pins 1-3 (←↑→) and Base (↓).
- **Touch:** no cursor; each marker has a full-body `Hit` TextButton (`MV:501-517`).
- **Snap** (`CUR:67-82`): the nearest visible pin whose grab point is within **72 px** × pixelScale
  (clamp(h/1080, 0.6, 2)). Diorama grab point = the marker's well, **97 design px** × markerFactor above the foot
  (`MV:74`, `:1528-1530`). Hover change → "ui_hover" once k > 0.7.
- **Pick** (`MC:469-506`): click (unprocessed MouseButton1) / A on the hovered pin needs k > **0.7** (`MC:508-513`,
  `:1279-1288`); keys 1-9 / 0 (`INC:209` SuperJumpTargetPressed). Invalid → "ui_error" + the marker shakes; valid →
  `RequestSuperJump`, "ui_confirm", pop flash, picks spaced ≥ 0.5 s (rate limit 2/s, `MC:90`).

## 4. MapView: the pins on the stage (`PlayerGui.InkTacticalMap`, code-built, DisplayOrder 20, IgnoreGuiInset)

- **Diorama mode** turns on once the template has `Screen.Marker1` (`MC:689-706`, `:1024-1033`). The flat turf
  panel, title, kicker and hint hide; no backdrop dim (`MV:1009-1032`, `:1281-1295`).
- **Markers** (`MV:428-607`): each pin = a clone of `Marker1` named `Body` inside a **CanvasGroup** (`Marker<N>`,
  `MarkerBase`, `MarkerYou`), group 3 markers wide × 1.3 tall, AnchorPoint (0.5, 1): the foot stands on the projected
  ground point. Size: authored 160×213 design px × min(w/1920, h/1080) × **0.8** × crowdScale (1 up to 5 pins → 0.85
  at 10+) (`MV:70-72`, `:691-694`, `:1138`). Strokes / shadows rescaled from BaseThickness / BaseBlur… (`MV:610-636`).
  Clones are built on demand, one per pin (all teammates since 10-11).
- **Looks** (`MV:1034-1080`): Username = name (box widened for long names, ≤ 468 design px), Keycap.Key = key per
  device ("" hides: touch, pad pins 4+, pins after 9) (`MC:711-731`), Avatar = `rbxthumb AvatarHeadShot` of
  AvatarUserId / UserId (`MC:734-746`). Splatted: Status in the well = respawn seconds (ceil, ≥ 1) or "X", avatar
  60 % see-through; "↑" while the teammate super jumps (`TP:124-133`). Not pickable → GroupColor3 grey
  (150, 148, 166) and 85 % fade. Planned (splatted plan) → "ON RESPAWN" Tag above the name. Hover / planned / YOU →
  well stroke in the team colour at 1.8×.
- **Motion today (all per-frame maths, no TweenService):** scale 0.6→1 with pinFade = smooth(0.62, 1, k); hover
  ×1.12 and ZIndex 80; ok pick pop +20 % over 0.3 s; refused pick shakes sin(60t)·5 px; depth order ZIndex 30-70 by
  screen y (lower = in front) (`MV:1085-1095`).
- **YOU** (`MV:1205-1251`): the same marker at 0.85, ZIndex 29 (under the pins), no key / avatar, a chevron in the
  well turned toward a point 12 studs ahead; its "YOU" label hides when a pin stands within 0.75 marker widths.
- **Base** (pin 0): Username "Base", key 0 / ↓, avatar hidden, home icon (ring + stem + down chevron) (`MV:384-411`).
- **Crowds** (`PS:59-120`, `MV:1149-1204`): base first, then by key; a marker that would cover an earlier one moves
  to the cheapest free slot (half-box steps sideways up to 4 boxes, rows above cost ×1.5, below ×2.6, last slot kept
  within 0.6 box), eased at 14 /s, with a leader line (4 design px) + ground dot (14 design px) (`MV:1099-1133`).
- **Preview arc** (`MV:929-945`, `CUR:122-133`): 18 dots (7 px, white / team colour alternating) on a quadratic curve
  from YOU to the hovered pin's ground point, lift min(220, 0.55·len + 40) px; only for a valid pin, not when planning.
- **Edge bands:** TiltTop (top 28 %) and TiltBottom (bottom 22 %), colour (8, 10, 18), gradient 0.35 → 1
  transparency, fading in with smooth(0.3, 0.95, k) (`MV:718-737`, `:1285-1287`).
- **Pins** (`TP:111-158`): every teammate (players + bots) in **combatant-id order**, keys 1-9, Base = 0; enemies
  never. Valid = you can jump (alive, CanSuperJump state, controls free, nothing pending) and the mate is alive and
  not jumping. Note: `StageMapScreen.teammates(store)` uses the Store's first-seen order, not this order (`SMS:731-743`).

## 5. StageMapScreen binder and template

- **Feature detection** (`SMS:444-499`): `Screen.MapName` present and no `StageTitle` → "Teleporting" path; else the
  Group 311 path (`Drafts.StageMapScreen_Group311`, title + player rows). MapController separately looks for
  `Screen.Marker1`. Swapping templates = rollback, no code change (`teleporting_live/CHANGES.md` Undo).
- **Template parts** (TPL; centres in 1920×1080 px): `MapName` frame (Shadow + Text, FredokaOne, tilted 7.5°)
  (279, 128) 564×115; `Description` (260, 244) 530×87; `SuperJumpBar` (962, 977) 1115×100 = Pill + Keys{Key1-4,
  KeyTab, BaseLabel, ReleaseLabel} + JumpLabel; `Marker1/2/3` 160×213 (Pin, Well{UIStroke, AvatarClip CanvasGroup >
  Avatar}, Keycap > Key, Username); `Weapons` (1746, 777) 300×400, an **empty** area.
- **Bind** (`SMS:502-542`): hides `Marker1-3` and `Weapons` (`TELEPORTING_HIDDEN`, `:140`); reads MapName /
  Description as lines; clones `Keys.Key1` and `Keys.BaseLabel` (or `JumpLabel`) as prototypes, hides the authored
  bar parts (`:141`); lays out a keyboard bar at once.
- **Step** (`SMS:700-728`): MapName = `Catalog.mapName(MapId)`, Description = `Catalog.modeName(ModeId)` or the respawn
  line; lines fitted to their text from the authored left end (TITLE_MAX 660 / DESCRIPTION_MAX 700 design px,
  `:426-442`); on touch both shift right of the MAP / SETTINGS column (`:648-661`).
- **Device key bar** (`SMS:262-332`, layout `:339-354`, rebuild `:545-591`): keyboard `[1] [2] [3] Super Jump to a
  teammate [0] Base · Point + click a pin · [M] Release` (4+ mates → `[1-N]`, max 9; 1 mate "your teammate");
  gamepad `[←] [↑] [→] … [↓] Base · Right stick + [A] to pick · [VIEW] Release`; touch `Tap a teammate or Base to
  Super Jump · Tap MAP to close`; splatted `[1-N] Plan your Super Jump for the respawn · …` (no Base). Pill fits
  content (pad 34, key gap 22, gap 18, key ≥ 50, height 100, > 1240 design px shrinks). Map key = `mapKeyText`
  (`GS:581-586`: "TAB" only if Tab were bound to Map, so "M").
- **barLift** (`SMS:596-631`, `:671-697`): moves the bar up to stay 12 px above GameplayHUDScreen `Screen.Loadout` /
  `Screen.HealthBar`. The live GameplayNew template has neither part, so the lift is 0 today (inferred).

## 6. Super Jump, end to end

1. **Request:** `Net.Client.Fire("RequestSuperJump", { TargetKind = "Spawn" | "Combatant", TargetCombatantId })`
   (`MC:486-490`); c2s rate 3 burst / 2 per s (`REM:64`); schema `SJS:72-75`. Valid pick → movement locked
   ("SuperJump", `MC:495-496`) until Land / Cancel / leaving the jump states, or 2 s without an answer (`MC:93`).
2. **Server** (`SJS:115-135` → `SJM:462-487`): splatted → respawn **plan** (mode `RespawnRules.SuperJumpOnRespawn`:
   true in TDM, CTF, Turf War; teammates only; runs after the respawn within 4 s) (`SJM:383-400`). Else
   `CheckJumper` (UnknownCombatant, Busy, ControlsLocked, Dead, State, NoCharacter; `SJM:277-298`) and
   `CheckTeammate` (Self, UnknownTarget, NotTeammate, TargetDead, TargetJumping, TargetUntrusted; `SJM:309-331`) or
   NoSpawn. Refusal → private Cancel with Reason (toast text `JM:108-124`); forged reasons → security report "Low".
3. **Charge 0.75 s** (`PC:377`): state SuperJumpCharge, body held by the server, vulnerable, weapon reset, "Charge"
   event to everyone (marker follows the teammate) (`SJM:410-460`).
4. **Launch** (`SJM:522-581`): target dead / untrusted → TargetLost / TargetUntrusted; landing 4.4 studs short of the
   mate (probed), fenced → the mate's feet or TargetFenced. Flight **1.15 + min(0.6, d/320) s**, apex 44 + 0.08·d
   studs, Invulnerable for flight + 0.2 s, no collision, kid form from 82 % (`PC:378-387`).
5. **Land** (`SJM:583-600`): KidAir with 48 studs/s down, 1 s validation grace, paint splat r 5.6, "Land" event.
6. **No cooldown** anywhere (no cooldown in SJS / SJM / PlayerConfig); no player cancel (`AllowPlayerCancel = false`,
   `PC:400`). Cancels: death or any outside state change, character / combatant removed, match phase locks controls
   (`SJS:149-155`), `Cancel()`.
7. **Jumper sees** (`MC:533-589`): "super_jump" sound at Charge; at Launch `CameraController:SetFlightMode(true, To,
   remaining)` (firmer springs, +4.8 boom, +6 FOV, swings toward the landing, pitch −17° → −43° over 35-85 %,
   M13 CameraConfig:230-242); the overhead shot eases back to it; at Land shake 0.35 + "super_jump_land".
   VFX (`JM:2-24`, `teleport_vfx/CHANGES.md`): own thin trail, teardrops every 1.6 studs, goo every 6, launch splash
   + swirl; public landing marker = ring r 6.4 + 3-beam ink column + rising drops, swirl ripples every 0.55 s
   (charge) / 0.3 s (flight); landing big splat + 16-glob ring.

## 7. Visual extras while the map is open

- **No** BlurEffect, DepthOfField or ColorCorrection in the map code; only the TiltTop / TiltBottom bands (§4).
  FXController.ScreenFx's own grade / blur pulses (submerged tint, hurt, explosions) never check the map.
- **Turf:** the 2D turf raster is switched off in diorama mode (`MC:1027-1031`); you see the real world paint on the
  3D stage. No turf %, no score on the map (the HUD Top hides).
- **Enemies:** never pins and not filtered: their 3D bodies render normally (red Occluded team outline). Teammates'
  green AlwaysOnTop outline uses camera rays (CharacterVisualConfig.TeamOutline); not checked under the overhead view.
- **Landing marks:** the 3D JumpMarkers show in the world; the flat map's mark rings are not drawn in diorama.
- Kill feed and combat text stay; the corner minimap card hides.

## 8. Tests that pin this screen (and what a template swap must keep)

- **Hud/HudScreens.spec "StageMapScreen"** (`HS:2036-2135`, 3 tests): `Inspect().Design == "Teleporting"`, MapName
  "Tidewater Plaza", Description "Team Deathmatch", `ExamplesShown == false`, exact bar strings (keyboard
  `[1-7] … [0] Base · Point + click a pin · [<mapKeyText>] Release`, 9 segments; touch 3 segments; splatted "Respawn
  in 4"), `Keys.Segment1` holds a `Keycap`; long name → TitleScale < 1, title right edge ≤ 960 and top ≥ 0 design px;
  the Group 311 test skips when `Drafts.StageMapScreen_Group311` is gone.
- **SuperJump/Map/MapDiorama.spec** (11): MapCamera fit (6 aspects × 4 Downs × 3 stages), blend, projection, lean,
  heights; MapView with the template's `Marker1` (found recursively; skips without it): needs `Username`, `Keycap` >
  `Key`, an ImageLabel `Avatar`, a `Well` (code adds Status / Tag / HomeRing / Arrow / Hit); `Marker<N>`,
  `MarkerBase`, `MarkerYou` names and z-order; 10 v 10 crowd; pure bar tests (`barSegments`, `barLayout`, `barLift`).
- **SuperJump/Map/MapHint.spec** (`MHint:58-70`, `:131-134`): Group 311 classic hint; skips without it.
- **SuperJump/Map** MapHelpers (TargetPins, MapCursor), PinSpread (6), JumpMarkers (7), TurfRaster; **Hud/DeathFlow**
  `splatGate`; **CrossPlatform/Coverage + Glyphs, InputCamera/InputProcessor, Weapons/InspectGate** pin Map and
  SuperJump0-9 bindings.
- **UIKit/UiScreens.spec** (`UIS:31-39`, `:59`, `:90-95`): exactly **21** Keys.UiScreens, each with a rule and a unique
  DisplayOrder, StageMapScreen < LobbyScreen, frees the cursor. **UIKit/Contracts.spec** (`gameplay_new/code_map/specs/
  …UIKit__Contracts__spec.lua:248-259`): 21 screens, key == value. **UIKit/OpenWipe.spec** (`OW:64-83`): StageMapScreen
  must NOT have OpenWipe. **UiTemplatesLive.spec** (playtest): every Keys.UiScreens name is a ScreenGui in UITemplates.
- **A swap must keep:** ScreenGui named `StageMapScreen` in `StarterGui.UI` (old one to Drafts); `Screen.MapName`,
  `Screen.Description`, no `StageTitle`; `Screen.SuperJumpBar` with `Keys.Key1` (Keycap.Key) and `Keys.BaseLabel` or
  `JumpLabel`; `Screen.Marker1` as a **direct child** of `Screen` with the parts above. MapView hard-codes the marker
  at 160×213 design px with the well centre 97 px above the foot (`MV:71`, `:74`); other proportions need those
  constants changed. New example parts must be hidden or driven (`ExamplesShown`). New InputConfig actions need pad +
  touch inputs (Coverage / Glyphs); a new c2s remote needs RemoteFuzz and NoClientDamage review.

## 9. The "version line"

- Built in two places, both refreshed **once a second** while their screen is open:
  - `LoadoutModel.version(placeVersion, country, pingMs)` (`LM:896-910`): `"v" .. game.PlaceVersion .. " (BETA)"`
    • country NAME (ISO code from `LocalizationService:GetCountryRegionForPlayerAsync`, mapped by
    `LoadoutModel.Countries` `LM:186-…`, e.g. US → "United States") • `math.round(GetNetworkPing()*1000) .. "ms"`.
    Shown on the InkShot Loadout (WeaponsScreen) `Screen.Board.Version` (`WS2:267`, `:280`, `:1102-1111`,
    `:1404-1414`). This is the "v12544 (BETA) • United States • 34ms" format (loadout plan D17).
  - `SettingsInkShot._updateVersion` (`SIS:1932-1962`, refresh `:1759-1765`): the same line but the ISO **code** ("US").
- Roblox gives no server region, so "United States" is the player's own country.

## 10. Maps and modes (title / description sources)

- Rotation maps (`ROT`): **TidewaterPlaza**, **TestArena** (5 v 5 with bots), **TestingMap** (10 v 10);
  each hosts **TeamDeathmatch** and **CaptureTheFlag** (600 s; score limits 100 / 10). DEV Turf War is a dev match.
- Display names (M13 `UIController.Catalog:103-117`, `:237-257`): "Tidewater Plaza", "Test Arena", "Testing Map";
  modes via `Shared.Modes.ModeCatalog` DisplayName: "Team Deathmatch", "Capture the Flag", "Turf War", "Free-for-all",
  "Gun Game", "Duels", "Dummy". ModeCatalog also has one-line Descriptions, e.g. TDM "Splat the other team. First to
  the splat limit, or the most splats at time, wins.", CTF "Steal the enemy flag and bring it to your base to score.",
  Turf War "Ink the most ground before time runs out. Walls do not count; the floor does."
- The map model's own `DisplayName` attribute (e.g. TidewaterPlaza builder: "Tidewater Plaza") only feeds the classic
  flat map's upper-case title (`MC:398-402`).

## 11. Facts that matter for the planned redesign

- **Tilt / pan:** lean = 3 constants (`CAM:34-36`) + `leanTarget`; the look point never moves (no pan), no zoom.
  Crane timing = `PlayerConfig.SuperJump.Map.OpenTime / CloseTime` (also drives pin fades and the 0.7 click gate).
- **Goo open / close:** reusable pieces `Client.UI.GooWipe`, `SplatWipe`, `InkSplatter`, `InkSplat`, UiFx DripStyle
  "Ooze", the death screen's goo tween. UiScreens Transitions restore every transparency when a fade ends.
- **X close:** Map is a Hold on keyboard and pad; InputController has no public force-close (`SetVirtualAction("Map",
  false)` clears only the touch source, `Unlatch` only ToggleOn latches). Esc = Roblox menu. A click on a GuiButton
  is "processed", so it never picks a pin (`MC:1283`).
- **Teammate cards:** the binder gets the HUD Store: per combatant `Weapons[1..3]` (attributes WeaponPrimary /
  Secondary / Utility), `ActiveSlot`, `SpecialId`, `Skins`, `HP/MaxHP`, `Alive`, `RespawnAt`, K/D/A, `AvatarUserId`,
  `TitleId` (`ST:32-67`, `:131-133`); gun pictures via `MatchHud.WeaponIcon.Set(container, id, size?, "Sketch" |
  "Model")`. Cards on StageMapScreen (23) draw over the pins (InkTacticalMap, 20).
- **Studio checks:** `MapController.DevBridge` State / Open / Hover / Select(i | 0); `UIController.DevBridge` Scene "Map".
