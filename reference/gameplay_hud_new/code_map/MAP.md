# GameplayHUDNew: code map of the live match HUD (WIP place, read 2026-10-16)

Read-only pass for the new Figma match HUD "GameplayHUDNew". Nothing in the place was changed and no playtest was run.

## Source of truth for this map (read this first)

- **Roblox Studio was NOT connected.** `list_roblox_studios` returned no studios on four tries (2026-10-16, about
  11:55 to 12:30). Every fact below comes from **local mirrors**, so a Studio edit made after the mirror date is not
  seen. Re-check the marked items in Studio before building.
- The newest copy of each script was used:

| Alias | Local file (under `reference/`) | Studio script | Mirror date |
|---|---|---|---|
| **GN** | `gameplay_new_live/code/GameplayNew.lua` (50347 B; byte-identical to the 10-15 16:15 pull `settings_inkshot/build/rebind/pull/…GameplayNew.lua`) | `StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayNew` | 10-14 19:53 / 10-15 |
| **MH** | `settings_inkshot/build/rebind/after/MatchHud.lua` (119216 B, pulled back from live) | `…UIController.MatchHud` | 10-15 16:58 |
| **GS** | `gameplay_new_live/code/GameplayScreen.lua` (212107 B) | `…MatchHud.Screens.GameplayScreen` | 10-14 19:24 |
| **TPL** | `gameplay_new_live/code/template_v2.lua` | the builder of the live template | 10-14 |
| **IC** | `settings_inkshot/build/rebind/after/InputConfig.lua` (17246 B) | `ReplicatedStorage.Shared.Config.InputConfig` | 10-15 16:58 |
| **KB** / **KH** / **HK** / **INC** | `…/rebind/after/KeyBinds.lua`, `KeyHints.lua`, `HudKeycaps.lua`, `InputController.lua` | `Shared.Input.KeyBinds`, `…MatchHud.KeyHints`, `…MatchHud.HudKeycaps`, `Client.Controllers.InputController` | 10-15 16:58 |
| **WC** | `settings_inkshot/build/zoom/after/…WeaponController.lua` (91811 B) | `Client.Controllers.WeaponController` | 10-15 16:24 |
| **EC** | `settings_inkshot/build/rebind/pull/…EquipController.lua` (39069 B) | `Client.Controllers.EquipController` | 10-15 |
| **SPS** | `admin_dashboard/build/agents/match/after/SpecialService.lua` (43096 B) | `ServerScriptService.Server.Services.SpecialService` | 10-14 17:25 |
| **ST**, **SSC**, **SPC**, **AB** | `gameplay_new/code_map/src/…Store.lua`, `…SubSpecialController.lua`, `…SpecialConfig.lua`, `…AbilityBar.lua` | MatchHud.Store, SubSpecialController, Shared.Config.SpecialConfig, Screens.AbilityBar | 10-14 |
| **LM** / **WS2** / **CAT** | `loadout_inkshot/build/model/LoadoutModel.lua`, `…/lead/code/WeaponsScreenV2.lua`, `…/stage/pull/ItemCatalog.lua` | LoadoutModel, WeaponsScreenV2, Shared.Config.ItemCatalog | 10-15 |
| **SIS** | `settings_inkshot/build/code/new/SettingsInkShot.lua` | `…UIController.Menus.Screens.SettingsInkShot` | 10-15 17:22 |
| **TC** | `gameplay_new_live/input/after/TouchConfig.lua` | `Shared.Config.TouchConfig` | 10-14 |
| **M13** | `weapons_redesign/code/mirror/<dotted name>.lua` (a near-full place mirror: 1345 scripts) | as named | **10-13** |

- **M13 is three days old.** It is used only for modules that no later session reports touching: KillRewards,
  ProgressionConfig, CombatTextScreen, HudCallouts, DamageArcs, RotationConfig, CTF mode, ObjectiveService, Rarity,
  BombService, SubWeaponConfig, TeamConfig, Remotes (old lines). CombatTextScreen, HudCallouts and DamageArcs are
  byte-identical between M13 and the 10-14 code_map copies.
- **Activity after the newest mirror:** the only reference folder changed after 10-15 17:46 is
  `gamemodes_screen/` (10-15 22:03), which holds only a video and frames, so probably planning only. **Unverified.**

---

## A. The GameplayNew binder and the live template

### A1. How it is bound

- MatchHud requires GN at `MH:130`.
- `MatchHud._bindScreens` binds GameplayScreen first, then GameplayNew **only if** `gui:GetAttribute("Layout") ==
  "GameplayNew"` (`MH:822-841`). It passes:
  - `Actions = MatchHud.gameplayNewActions(self)` (`MH:653-719`);
  - `Cooldowns = MatchHud.gameplayNewCooldowns(self)` (`MH:722-738`);
  - `Motion` = the shared HudMotion when `Redesign = true`.
- The touch BOARD signal `InputController.BoardToggled` toggles `self._boardToggled` (`MH:833-840`).
- **Step order:** GameplayScreen `Step` (`MH:2405-2414`), then `GameplayNew:Step(frame, { Visible = true, MapOpen,
  BoardOpen = boardHeld(self) })` (`MH:2416-2428`).
- `GameplayNew.new` returns nil when there is no `Screen.Top.Score` (`GN:514-519`). That is how the parked V1
  template binds nothing.
- The same pass also binds these on the template:
  - `DamageArcs` (`MH:844`);
  - `InkWarning` (`MH:845`);
  - `HudCallouts` (`MH:848`);
  - `AbilityBar` (`MH:851`): it returns nil because GameplayNew has no `Screen.Abilities` (`AB:513`);
  - `HudKeycaps` (`MH:855`);
  - `EnemyBars` (`MH:864`).

### A2. What GameplayNew draws (`GN`, header `:1-37`)

**Top: score pill** (`stepTop`, `GN:756-847`)
- The viewer's team is always on the left: `store:LocalTeam()`, `store.Match.TeamScores[team]`.
- The digits' UIGradient is painted from `store:TeamColor(team)`. A point punches the digits ×1.18 over 0.3 s.

**Top: clock**
- `GameplayScreen.remaining(store, ServerNow)` (`GS:1441`): `Rotation.RoundEndsAt`, else `MatchEndsAt`.
- Formatted by `TimerModel.format`, with a "+" prefix in overtime.
- Colours: yellow ≤ 60 s, red ≤ 10 s, pink ≤ 3 s. The number stamps at 60, 30 and 10…1.
- Tag text: "Time Left" / "Overtime" / "Time's up!".

**Top: mode line** (`GameInfo`)
- `GameplayNew.shortMode` (TDM / CTF / TURF / ZONES, else initials; `GN:103-111`).
- `teamSize` "NvM" counts `store:Participants()` per team.
- `layoutInfo` centres the pair using the real text widths.
- The old `ModeLabel` is hidden every frame; it stays in the template for the toast look and the touch layout.

**Roster** (`stepCards`, `GN:849-997`)
- **5 + 5 cards**: `KillBarModel.rank(teamList, localId, 5)` per team (`GN:869-871`). The viewer is always shown, in
  slot 5 with their real rank when lower. #1 sits next to the pill (`CardKeys`, `GN:77`).
- Each card shows:
  - `#n` (`KillBarModel.rankText`);
  - kills;
  - the headshot (`AvatarUserId`, else `UserId`);
  - the splat art tinted with the team ink;
  - the viewer's rank and kills in yellow.
- **HP bar:**
  - teammates show live HP;
  - **enemies show their real HP only for 4 s after losing some** (`EnemyHpWindow`, `GN:66`), else full;
  - the bar is 0 when splatted.
- **Splatted:** the card greys (0.25 s) and an X stamps; the colour comes back in 0.3 s with a punch.

**Player plate** (`stepPlayer`, `GN:999-1102`)
- Headshot, plus `LocalPlayer.DisplayName` (bots: `store:Name`).
- `HP.Cur` / `HP.Max`, with MaxHP defaulting to 200.
- Fill and trail grow from the bar's left edge (`fillTo`). The trail holds 0.35 s, then catches up at 1.3 bar/s.
- Colours: lime above 80 %, then 60 % yellow → 0 % red (`HealthStops`, `GN:68-75`).
- A hit shakes the plate (5 px, 0.22 s) and flashes the headshot red (0.3 s).
- **Critical:** `Health.Critical` "CRITICAL HEALTH!" stamps at ≤ 30 % (`CritAt`, `GN:59`). The number and fill pulse.

**Gun slots** (`stepSlots`, `GN:1137-1268`)
- **4 slots.** Slots 1-3 come from `entry.Weapons[1..3]` (fallbacks `WeaponId` / `SubWeaponId`; `slotWeapon`
  `GN:1104`).
- **Slot 4 is the Special:**
  - icon from the slot attribute `Icon_<SpecialId>` / `IconDefault`;
  - `FillClip` = `SpecialCharge` in the player's ink;
  - `Ready` "READY";
  - `Lock` = whole seconds left of `SpecialLockedUntil` (`GN:1228-1254`).
- **Held slot grows:**
  - frame 128×115 → 128×128 over `SelectTime = 0.12` s with a cubic ease, sharing the bottom edge (`slotRect`,
    `GN:504`, `SlotHeights` `GN:82`);
  - the held slot punches ×1.08;
  - the others are drawn at transparency 0.38.
- **Gun picture:** `WeaponIcon.Set(render, id, …, "Model")`.
- **Grenade:** the slot-3 gun greys while `entry.Ink < Catalog.subInkCost(SubWeaponId)` (InkCost 50), and punches when
  ink allows again.
- **Reload rise:** the held gun's `FillClip` rises with `ReloadEndsAt`.
- **Badge text:** `KeyHints.text("Slot"..i)`, or `KeyHints.text("Special")` for slot 4 (`GN:1192`).
- **Weapon name:** `Catalog.weapon(id).Name` of the held gun, e.g. "Ink AK" (`GN:1257`). It stamps ×1.3 on change,
  is hidden on touch, and has **no colour logic**.

**Key bar and Controls column** (`bindKey` `GN:719-725`; `stepKeys` `GN:1270-1307`)

| Button | KeyHints action | Action wired |
|---|---|---|
| `KeyBar.BoardBtn` | Scoreboard | Board |
| `KeyBar.ReloadBtn` | Reload | Reload |
| `KeyBar.MeleeBtn` | Melee | Melee |
| `Controls.EmoteBtn` | Emote | Emote |
| `Controls.SettingsBtn` | Settings | Settings |
| `Controls.SlideBtn` | Slide | Slide |
| `Controls.InspectBtn` | Inspect | Inspect |

- **Cooldown sweeps** are a runtime `Sweep` frame in each Keycap that fills from the bottom (`makeSweep`):
  - Melee: `WeaponController:GetMeleeCooldown()`;
  - Slide: `MovementController:GetSlideCooldown()`;
  - Reload: a fixed `/0.9` s divisor (`GN:1291`).
- A button hides when its key text is "" (except on touch, where GameplayScreen hides the whole bar).

**Map open:** GameplayNew hides `Player`, `GunSlots` and `WeaponName` (`GN:1316-1328`).

**Store fields read each Step:**
- From the Store:
  - `Match.TeamScores`, `Match.Overtime`, `Match.ModeId`;
  - `Rotation.ModeId`, `Rotation.RoundEndsAt`;
  - `Player.CombatantId`;
  - `LocalTeam()`, `Participants()` (Id, TeamId, Kills, Deaths, Assists), `TeamColor`, `InkColor`, `Name`.
- From each card's entry: Alive, HP, MaxHP, AvatarUserId, UserId.
- From the local entry: Kind, ActiveSlot, Weapons, WeaponId, SubWeaponId, Ink, Reloading, ReloadEndsAt,
  SpecialId, SpecialCharge, SpecialReady, SpecialLockedUntil.
- The Store `Combatant` type is at `ST:32-67`; its methods are at `ST:336-452`.

### A3. What GameplayScreen still does on the same ScreenGui (GS)

| Part | What GameplayScreen does |
|---|---|
| Kill feed | `_stepFeed` `GS:2739`, `OnElimination` `GS:2508`; pill rows; `KillFeed` moved +82 px under the roster |
| Crosshair | CrosshairRig + horizontal ink gauge (`CrosshairStyle = "Rig"` on `Screen.Crosshair`) |
| Minimap card | `MountMinimap` `GS:3242`; key cap from `mapKeyText` `GS:581`, "M" / VIEW / none on touch; moved −74 px |
| Toast | `SetToast` `GS:3179` (unused when the HudCallouts pill exists) |
| Goal line | `Top.GoalLabel`, "First to N!", re-centred under GameInfo by GN |
| Lobby [L] row | `Controls.LobbyKey`, `SetLobby` `GS:3225`, click → `MatchHud:PressLobby` `MH:1301` |
| KeyBar / Controls visibility | `_showParts` `GS:3744-3766`: hidden on touch and while the map is open |
| Map-open hiding | `SetMapOpen` `GS:3160` hides ModeLabel, Top, Crosshair, Minimap |
| Low-HP edges | `Overlays.LowHealthEdge` red edges at ≤ 30 % (`lowHealthAlpha` `GS:4246`) |
| Other overlays | scrims, enemy-ink border, InkFx |
| Kill bar | its own kill bar is skipped because there is no `Top.Roster` (`GS:1581-1583`) |
| Lead logic | V1 leader glow / shine on the V1 TopBar only; the pure `GameplayScreen.leaderOf` (`GS:1923`) is reusable |

Bound by MatchHud on the same root:
- **HudCallouts** (`M13 …HudCallouts.lua:8-22`): `KillBanner`; `Countdown` (the last 10 s: 10…1 in a ring, red from
  3); `Callout` (1 Minute / 30 Seconds Left!, QUEST COMPLETE!); `SpecialPrompt` (the notification pill).
- **DamageArcs** (`M13 …DamageArcs.lua:1-33`): copies of `IncomingShot.Indicator`, tinted with the attacker's ink,
  that linger and track the attacker.
- **InkWarning:** "NO INK" / "RELOAD [R]".
- **EnemyBars:** world billboards.

### A4. The live template `StarterGui.UI.GameplayHUDScreen` (from TPL + the V1 tree; NOT re-read in Studio)

**ScreenGui**
- Enabled = false (a template), IgnoreGuiInset, ResetOnSpawn = false. At runtime it is cloned at DisplayOrder 8
  (ScreenPolicy layer Hud).
- **Attributes:**
  - `Layout = "GameplayNew"` and `Version = "GameplayNewV1"` (`TPL:335-337`);
  - `FigmaNode = "GameplayNew 753:492 (2026-10-14) + …"`;
  - kept from V1 (swap.lua matched them): `Redesign = true`, `TeamColors = true`, `AmmoCount = false`,
    `DesignWidth / DesignHeight = 1920 / 1080`, `TopScale`, `RedesignNote`.
- **Counts** (CHANGES): Frame 200, ImageLabel 159, TextLabel 132, ImageButton 11, UIStroke 149.

**Children:** `Scaler` (LocalScript, not run in the clone), `Screen`, and `Overlays` (TopScrim, BottomScrim,
LowHealthEdge).

**`Screen` children** (V1 attribute `ScoreSpread = 24`), with 1080p rects from the import plan
(`gameplay_new_figma_export/plan.lua`) and TPL moves:

| Child | Rect (x × y) | What it holds |
|---|---|---|
| `Top` | 316–1593 × 10–201 | `Score` (Pill, AllyScore, Dash, EnemyScore, Label "Score") 872–1048 × 16–90 · `Clock` (Icon, Time, Tag.Bg / Label) 895–1008 × 94–166 · `Ally` 316–856 × 10–160 (Ally1-5) · `Enemy` 1053–1593 × 13–169 (Enemy1-5) · `GameInfo` (Mode, Size) 903–1008 × 171–201 · `GoalLabel` (moved, y 204–226) |
| card parts | – | `Splat` (Ink, Shine, Drop1-4 each with a Shine child, `Well` (Avatar, X, UIStroke)), `Rank`, `Kills`, `HP` (Trail, Fill) |
| `Player` | 35–603 × 943–1043 | `Pfp` (Avatar 41,949 88×88; runtime Flash) · `Health` 143–603 × 978–1043 (Plate, HealthBar.Trail / Fill, HP.Cur / Max, PlayerName, Critical) |
| `GunSlots` | 1375–1890 × 858–986 | `Slot1`-`Slot4` **ImageButtons** (Shape, Render, Badge.Key, FillClip.FillArt; Slot4 + Ready, Lock and attributes `IconDefault`, `Icon_InkTempest`, `Icon_TidalSlam`). Slot1 1375–1503, Slot2 1504–1632, Slot3 1633–1761, Slot4 1762–1890 |
| `WeaponName` | 1478–1898 × 825–865 | TextLabel |
| `KeyBar` | 1375–1869 × 993–1043 | Plate, `BoardBtn`, `ReloadBtn`, `MeleeBtn` (ImageButtons; Keycap.Key + Label) |
| `Controls` | 1722–1890 × 427–653 | `EmoteBtn`, `SettingsBtn`, `SlideBtn`, `InspectBtn` (ImageButtons), plus `LobbyKey` (moved; 1890-right × 667–713; `Hit` TextButton) |
| kept from V1 | – | `KillFeed` (1508–1888 × ~178–282), `ModeLabel` (hidden), `Crosshair`, `Actions` (hidden; InkWarning copies `ReloadKey.Keycap`), `ToastSlot`, `Minimap` (22–278 × ~591–930), `IncomingShot`, `Countdown` (V1 rect 875–1045 × 294–464), `Callout`, `SpecialPrompt`, `KillBanner`, `EnemyInkBorder`, `EnemyHealthbar` |

- Gone (pinned by spec): `Abilities`, `WeaponPanel`, `HealthBar`, `Loadout`, `Top.TopBar`, `Top.Roster`
  (`Tests.Hud.GameplayNew.spec`).
- `QuestCompletedScreen.CoverParts = "Top.TopBar, Top.Roster, Top.Score, Top.Clock, Top.GameInfo, Top.Ally,
  Top.Enemy"` (`gameplay_new_live/code/swap.lua:25`). The V1 value is in `CoverPartsV1`.

---

## B. Loadout and weapons in a match

**Profile loadout** (schema v12)
- `Loadouts[1..4] = { Primary, Secondary, Utility, Special, Skins = { [slot] = SkinId }, Random? }`
  (`settings_inkshot/build/rebind/after/ProfileSchema.lua:13-14,112-114`). The "Ability" pick is the **Special** field.
- **EquipController** (`EC:1-46`) shows the Equip frame ~0.55 s after a splat and at lobby SPAWN:
  - pick Primary / Secondary / Utility / Ability;
  - quick loadouts 1-4;
  - `RequestEquipLoadout` (v2 draft mode).
  - Its CAS priority is **3100** (`EC:394`).

**Hotbar slots** (`M13 ReplicatedStorage.Shared.Weapons.WeaponSlots.lua`; `CAT:137-144`; WeaponConfig at
`admin_dashboard/build/agents/weapons/pull/WeaponConfig.lua`)

| Slot | What it holds |
|---|---|
| 1 Primary | Ink AK (starter, `:203`), Ink Burst Rifle 1500 (`:517`), Ink Shotgun 2000 (`:456`), Ink Sniper 3000 (`:391`) |
| 2 Secondary | Ink Pistol (starter, `:258`), the only one |
| 3 Utility | Ink Grenade (starter; a throwable, SubWeaponConfig) **or** Ink RPG 3500 (WeaponConfig `Slot = "Utility"`, `:575`) |

- Swell Roller, Tidebucket Slosher and Gyre Splatling are `Retired` (`:310,:638,:698`).
- Skins per slot are on the record attributes `SkinPrimary` / `SkinSecondary` / `SkinUtility` (`M13 Keys.lua:56-58`,
  `WeaponSlots.lua:60`). The Store keeps them as `Skins[1..3]` (`ST:135-139, 294-302`).

**Switching** (`WC:36-57, 2006-2011, 2213-2219`)
- `InputController.SlotPressed` (1 / 2 / 3, d-pad ← ↑ →, touch slot row) and `SlotCyclePressed` (wheel; pad RB wraps)
  → `RequestSwitchSlot` (`M13 Remotes.lua:86`, slots 1-3 only).
- `WeaponController:SwitchSlot(slot)` is the HUD's call (MatchHud `_switchSlot` `MH:1003`).
- Studio DevBridge: "Slot" (`WC:1945`), "Cycle", "Reload", "Arsenal". `Store.ActiveSlot` is clamped 1..3.

**Grenade on G** (`SSC:1-26`)
- G (pad B, touch BOMB): hold to aim, release → `RequestThrowBomb` (`M13 Remotes.lua:61`).
- It is a quick throw from any slot. With an Ink RPG utility, G selects slot 3 instead.
- With slot 3 in hand, Fire aims / throws, then the weapon returns to the previous slot.

**Special on 4 / Q** (pad Y, touch SPECIAL; `IC:124-129`)
- `SpecialPressed` with `SpecialReady` → `RequestUseSpecial` (`SSC:12-13`, `M13 Remotes.lua:62`).
- **4** works only where the "Slot" group is on (`KeyGroups`), so 4 on the held map = Super Jump pin 4.

**Quick Melee on F** (pad R3, touch MELEE; `IC:324-328`)
- `MeleePressed` → `WeaponController:TryMelee()` → `RequestMelee` (`WC:96-103, 2231-2239`).
- MeleeConfig (`gameplay_new_live/melee/new/MeleeConfig.lua`): Damage 70 `:45`, Range 2.6 `:46`, WindUp 0.25 `:48`,
  **Cooldown 0.9** `:49`; the server checks it with `CooldownSlack 0.05` `:57`.

---

## C. Rarity

- **Guns have NO rarity in data.**
  - WeaponConfig has no Rarity / Tier field (grep: none).
  - ItemCatalog weapon entries have none (`CAT:301-322`).
  - The loadout plan says so outright: "Guns have no rarity in the game" (`loadout_inkshot/PLAN.md:96`, D5 `:238`).
- **Canonical rarity = skins** (`M13 ReplicatedStorage.Shared.Config.Rarity.lua`): `Rarity.Order` `:27`,
  `Rarity.Tiers` `:29-35`, `Rarity.get(id)` falls back to Common.

| Tier | Stars | Colour (RGB) |
|---|---|---|
| Common | 1 | 180,186,196 |
| Uncommon | 2 | 112,214,120 |
| Rare | 3 | 90,160,255 |
| Epic | 4 | 184,110,255 |
| Legendary | 5 | **232,96,104 (coral red)** |

- Where skins name their rarity:
  - `ItemCatalog.Skins[skinId].Rarity` (field `CAT:92`, table `CAT:160-183`, export `CAT:415`);
  - the Koi premium skins are Legendary;
  - crate skins come from CrateConfig, whose `CrateConfig.Tiers` adds **Mythic** (no Mythic skin exists yet;
    `inventory/build/S/after/…CrateConfig.lua:54`).
- Titles have their own rarity set: Common / Rare / Epic / Legendary / Mythic / Developer (`M13 …TitleConfig.lua:24`).
- **UI price tiers for guns** (not data) are duplicated in two places that a spec keeps equal:
  - `EquipViewV2.Tiers` (`equip_frame_v2/build/code/EquipViewV2.lua:89-97`);
  - `LoadoutModel.Tiers` (`LM:126-137`), with fallback `PriceTiers` `LM:141-146` and `tierOf` `LM:279-293`.
  - Values: AK / Pistol / Grenade Common, Burst Rifle Uncommon, Shotgun Rare, Sniper Epic, RPG Legendary,
    Tidal Slam Rare, Ink Tempest Epic.
- **A second colour set**, the Weapons screen's `TIER_INK` (`WS2:42-45`), is closest to the Figma:

| Tier | Colour (RGB) |
|---|---|
| Common | 205,205,205 |
| Uncommon | 125,240,90 |
| Rare | **70,225,255 (cyan)** |
| Epic | **235,120,255 (pink-purple)** |
| Legendary | **255,225,80 (gold)** |

  D6 kept Rarity.lua's coral Legendary for skins and crates (`loadout_inkshot/PLAN.md:239`).
- **How the client can know the held item's rarity today:**
  - **Gun tier:** `id = store:Local().Weapons[ActiveSlot]` → `LoadoutModel.tierOf(id, ctx)` / `EquipViewV2.Tiers[id]`.
    Both are client modules outside MatchHud.
  - **Skin rarity:** `skin = store:Local().Skins[ActiveSlot]` → `ItemCatalog.Skins[skin]`, then `.Rarity` →
    `Rarity.get`. "Default" / "" has no entry, so it means Common.
  - No HUD code does either yet.
- **Name note:** the Figma's "Assassin's Talon" is not a game name. Gun names are "Ink AK" etc.; skin names are like
  "Koi" or "Rice Paper" (the Loadout card title is "Ink AK · Rice Paper").

---

## D. Abilities, specials, utilities

**Specials** (`SPC`; ids = ItemCatalog gear "Special", `CAT:312-313`)

| Id | Name | Kind | Lines |
|---|---|---|---|
| `TidalSlam` | "Tidal Slam" | Slam: leap + shockwave | `SPC:38-85` |
| `InkTempest` | "Ink Tempest" | Storm: thrown rain cloud, 6.5 s | `SPC:91-136` |

- Each weapon has a default special (ItemCatalog `weapon(...)` 4th argument). The loadout's `Special` overrides it.
- **Abilities 2-3 are "SOON" placeholders** with no ids in data: `LoadoutModel.SoonOf = { Ability2 = "Soon1",
  Ability3 = "Soon2" }` and `SoonNames = { Soon1 = "Rain Cloud", Soon2 = "Splash" }` (`LM:119-121`).
- **Utility:** `InkGrenade` "Ink Grenade" (SubWeaponConfig, `InkCost = 50` = half the tank, unlimited;
  `M13 SubWeaponConfig.lua:65`) or the Ink RPG gun.

**The Special's mechanics**
- The gauge is charged by painting; 50 % is kept on death. It is replicated as `SpecialCharge` / `SpecialReady`
  (`SPS:20-26`).
- **Lock:** `SpecialConfig.Lock.Seconds = 5` (`SPC:30-32`) after every spawn and after every use (from its end).
  - Server side: `setLock` writes the record attribute `SpecialLockedUntil` (ServerTime) (`SPS:536-541`, `:567`,
    `:634`).
  - `submitUse` rejects "Locked" (`SPS:715-718`), enforced only while a match is live.
  - Since 2026-10-08 the gauge is filled when the lock ends, so **"the special is a 5 s cooldown"** (`SPS:37`,
    `:640-655`).
  - The admin power InfSpecial skips it.

**Existing cooldown concepts**

| Thing | Cooldown | Enforced by | Where |
|---|---|---|---|
| Special | 5 s lock, one value shared by every special | server | `SpecialService` |
| Melee | 0.9 s | server | `RequestMelee` |
| Slide | 1.6 s (`SlideConfig.lua:47`; `:66` holds a separate Cooldown 1.3) | server | `RequestSlide` → MovementValidationService |
| Grenade | none, only ink cost and `MinThrowInterval 0.25` s | BombService | `M13 SubWeaponConfig.lua:36`, `BombService.lua:535-537,575-576` |

- V1 AbilityBar slots 2-3 only *faked* a 5 s countdown after each spawn (`AB:16-17`).

**Remotes:** `RequestUseSpecial` (3 / 2 rate), `RequestSpecialAction` (Tidal Slam steering), `RequestThrowBomb`,
`RequestMelee` (`rebind/after/Remotes.lua:91`).

**X and Z today**
- **Neither keyboard X nor Z is bound anywhere** in the mirrors.
- `Tests.InputCamera.InputProcessor.spec:302` **asserts Z resolves to nothing**, and `:292` asserts the same for E.
- Pad **ButtonX** = Reload (`IC:274-278`), Equip frame RESPAWN NOW / SPAWN, and lobby Deploy.

---

## E. Input

**InputConfig actions** (`IC`; CAS priority 3000 at `:428`; `GameplayNew = script:GetAttribute("GameplayNewInput") ~=
false` at `:61`, exported at `:490`)

| Action | Keyboard / mouse | Pad | Touch | Line |
|---|---|---|---|---|
| Fire | LMB | RT | FIRE | `:89` |
| Squid | LShift / RShift | LT | SQUID | `:97` |
| Jump | Space | A | JUMP | `:105` |
| SubWeapon (grenade) | **G** | B | BOMB | `:115-119` |
| Special | **4 (Slot group) / Q** | Y | SPECIAL | `:124-129` (rollback: F / Q, Y / R3) |
| Map (hold) | **M** | View | tap the map card | `:132-139` |
| SuperJump1-9 / 0 | 1-9 / 0 (Map context) | d-pad | pins | `:144-221` |
| Slot1-3 | 1 / 2 / 3 | d-pad ← ↑ → | slot row | `:228-250` |
| SlotNext / Prev | wheel | RB (wraps) / none | – | `:255-269` |
| Reload | R | X | RELOAD | `:274-278` |
| Zoom | RMB | L3 toggle | ZOOM | `:284-289` |
| Inspect | V | d-pad ↓ tap | INSPECT | `:296-300` |
| Emote | **B** | d-pad ↓ hold 0.3 s (`LongPress`) | EMOTE | `:309-314` |
| Slide | **C, LeftControl** | LB | SLIDE | `:317-321` |
| Melee | **F** | R3 | MELEE | `:324-328` |

- **Contexts:** Gameplay (`:350`, Emote / Slide / Melee on); Map (`:368`, fighting off); Menu (`:387`);
  Disabled (`:405`).

**Read outside InputConfig**

| Key | Reader | What it does | Line |
|---|---|---|---|
| **Tab** (hold) | MatchHud `boardHeld` | leaderboard | `MH:1981-1995`, via `KeyBinds.IsHeld("Leaderboard")` |
| **L** | MatchHud `_hookLobbyKey` | `PressLobby` / `RequestLeaveMatch`, refused "InCombat" for 5 s | `MH:1137-1147` |
| **K** / pad Start | LobbyController.InputRouting at **CAS 3050** | `UIController:OpenMenu("Settings")`, in the lobby and in a round | `rebind/pull/…InputRouting.lua:9,38,55-57`; `M13 LobbyController.lua:132` |
| **Left Alt** (hold) | InputController | frees the cursor (reason "HudAlt"), Fire suppressed | `INC:245-257` |
| `\` / `]` | admin | admin bar / dashboard | – |

- InputController signals: `EmotePressed`, `SlidePressed`, `MeleePressed`, `CursorFreeChanged`, `BoardToggled`
  (`INC:162-166`); `ToggleBoard` `INC:601`.

**CAS priorities**

| Priority | Bound by |
|---|---|
| 3000 | InputController |
| 3050 | lobby keys |
| 3060 | bundle card |
| 3090 | showroom |
| 3100 | Menus (`M13 Menus.lua:99`), EquipController (`EC:394`) |
| 3200 | KeyBinds capture (`rebind/after/KeyBindsController.lua:66`) |

- Menus runs in settings-only mode in the live game, so its old **P** pause and **C** cancel are inactive.

**Rebinding** (`KB`, switch: attribute `Enabled` on KeyBinds)
- 18 rows (`KB:264-283`): Fire, Zoom, Reload, Melee, SubWeapon "Grenade", Inspect, Squid, Jump, Slide, Slot1-3,
  Special, Emote, Map, Leaderboard "Score-Board", Lobby, FreeCursor. `MaxActions = 24`.
- **Reserved keys** (`KB:121-145`): Escape, **K (Settings)**, F9-F12, the system keys, "/", "\", "]", WASD and the
  arrows.
- Saved through `RequestSaveKeyBinds` (profile v12).
- KeyHints (`KH:29-44, 77-98`) and HudKeycaps (`HK:71-96`, 14 caps: 7 V1 + 7 GameplayNew) follow rebound keys.
- **There is no rebind row for a Drop action or for new ability keys.**

**Switch:** `GameplayNewInput = false` on InputConfig brings back the pre-10-14 keys (Special F / Q, no Emote / Slide /
Melee / Alt).

**Does "Drop" exist?**
- **Not on the client.** The only drop is CTF's server-side `RequestObjectiveAction { ObjectiveId, Action =
  "DropFlag" }` (`M13 ObjectiveService.lua:18-19`, remote `rebind/after/Remotes.lua:66`). No client module sends it
  (grep over M13 found no client caller).
- Nothing drops weapons.

**What "Menu" could mean**
- Settings, on **K** (reserved; the in-match SettingsScreen); Escape is Roblox's menu; L is Lobby.
- **M is the Map hold.** The Figma's own MAP card also says M.

---

## F. Coins and the points feed

**CombatTextScreen.PointsFeed** (`M13 …CombatTextScreen.lua:13-30`; identical in the 10-14 copy)
- Lines:
  - `KillRow` "+5p  Eliminated <name>";
  - `BonusRow1-2` "+3p Headshot" / "+5p Dominating!";
  - "+3p  Assisting" for an assist.
- Amounts are formatted "+Np" (`:771`); handlers are `OnKill` `:1356` and `OnAssist` `:1422`.
- Motion is an ink splat; the `Motion = "Classic"` attribute on PointsFeed rolls it back.

**Real values** (`M13 ReplicatedStorage.Shared.Modes.KillRewards.lua` labels `:58-63`, `forSplat` `:96`;
`M13 …ProgressionConfig.lua`)

| Reward | Coins | Line |
|---|---|---|
| PerSplat | **5** | `:79` |
| PerHeadshot | **3** | `:83` |
| PerDominating | **5**, at streak 3 | `:84`, `:100` |
| PerAssist | **3** | `:80` |

- Match rewards: Win 200 / Loss 80 coins.
- XP per splat is 40 (`:69`), but **no in-match XP feed exists**.
- The Figma's "+75 Coins Kill" / "+25 Coins Headshot" **do not match** the game's 5 / 3.

---

## G. Version, region, ping

**The version line exists, but only in the InkShot Settings panel:**
- Code: `SIS:1932-1962` `_updateVersion`, refreshed every second while open (`SIS:1759-1765`).
- Text: `"v" .. game.PlaceVersion .. " (BETA)"` • `LocalizationService:GetCountryRegionForPlayerAsync(player)` (an ISO
  **code** like "US", not "United States") • `math.floor(player:GetNetworkPing()*1000+0.5) .. "ms"`.
- Plan D13 notes that Roblox can't tell a game its server region, so the line shows your country
  (`settings_inkshot/PLAN.md:235`).

**Ping elsewhere:**
- `DiagnosticsController` sends `GetNetworkPing` to AnalyticsService every 30 s (`M13 …DiagnosticsController.lua:5-6,
  57-67`; `NetworkConfig.lua:20`).
- WeaponController uses ping for ink prediction (`M13 …WeaponController.lua:654,1018`).
- Nothing on the HUD shows ping today.

---

## H. Match data, the countdown, CTF, damage arcs

**Team sizes** (`M13 …RotationConfig.lua`)
- `MinTeamSize = 5` (`:86`): bots fill each team to 5. `MaxPlayers = 20` (`:87`).
- **TestingMap is 10 v 10** (`MinTeamSize = 10`, `:72`). TidewaterPlaza and TestArena are 5 v 5.
- Humans grow a team above its fill up to 20 in total.
- **So 6 cards per team can't show everyone in a 10v10. GameplayNew shows 5 + 5 today.**

**Scores**
- `store.Match.TeamScores` (team points) and `CombatantScores`.
- TDM: ScoreLimit 100, Duration 600 s. CTF: 10 captures / 600 s. Overtime max 60 s (`:76-77`).

**Last-10-s countdown:** HudCallouts `Countdown` (the ring + number, 10…1, red from 3, only while Live and not in
overtime; `M13 HudCallouts.lua:10-11`).

**Leading:** no "Leading!" text exists anywhere. `GameplayScreen.leaderOf` (`GS:1923`) is a pure helper; 0 means a tie.

**CTF flag events** (`M13 ServerScriptService.Server.Modes.CaptureTheFlagMode.lua`)
- Server banner texts: "FLAG TAKEN!" / "FLAG DROPPED!" / "FLAG RETURNED!" / "FLAG CAPTURED!" (`BANNER_TEXT`
  `:91-96`).
- `announce` (`:175-189`) sends Notify "Banner" with `{ Id, Text, ObjectiveId, TeamId, CombatantId, FlagTeamId }`.
- Client path: `MatchHud._onEvent` → `toastFor` (`MH:1635-1653`, `:1799-1801`) → `ShowCallout("Toast")` →
  `HudCallouts:Notify` (the small pill; `MH:2583-2612`).
- **The text is not team-aware**, so "Pink Took Your Flag!" would need client composition from TeamId / FlagTeamId.
- Team names are "Alpha" / "Bravo" (`M13 TeamConfig.lua:57-58`, `ST:129`). **Ink colour names exist per palette**:
  Tangerine / Cobalt, Bubblegum / Mint, Lemon / Grape, Aqua / Cherry, Lime / Magenta (`TeamConfig.lua:65-71`).
- `ObjectiveUpdated` (s2c) has no HUD consumer in M13. AudioCues plays FlagTaken / Dropped / Returned / Captured.

**Damage arcs:** `MatchHud.Screens.DamageArcs`, bound at `MH:844` with `Indicator = Screen.IncomingShot.Indicator` (the
designer's white arrow with an untinted `Shine` child).

---

## I. Specs, Drafts, rollback

**Specs that pin this HUD (ServerStorage.Tests…)**

| Spec | What it pins |
|---|---|
| `Hud.GameplayNew.spec` (13641 B) | part paths, including Slot1-4 FillClip / Render and Slot4 Ready / Lock; absent V1 parts; 1080p layout (feed under the cards, map above the plate, Lobby under Inspect, slots ∩ KeyBar = ∅, cards on one row); a fake 5v5 round (Weapons `{InkAK, InkPistol, InkGrenade}`, touch hides Slot4 and WeaponName, map hides Player and GunSlots); special lock / READY; pure helpers (`code/specs/GameplayNew.spec.lua:132-291`) |
| V1-era specs: `HudScreens`, `HudPolish`, `HudRedesignTop`, `HudRedesignAim`, `HudRedesignCallouts`, `HudOverlays`, `CrosshairRig`, `QuestToast`, `QuestBurst` | read the parked V1 through `ServerStorage.DevTools.HudV1Template`, **which only redirects when the live template's `Layout == "GameplayNew"`** |
| `Hud.HudCues.spec:453` | `#HudKeycaps.Caps == 14`; Special 4 / Q, Melee F |
| `SuperJump.Map.MapHint.spec:142-144` | the loadout is `Loadout` or `GunSlots` |
| `UI.Layout.spec:72-74` | the Special hint is "4" |
| `CrossPlatform.TouchLayout.spec:143` | `GAMEPLAY_NEW_PARTS = { Player, GunSlots, WeaponName, KeyBar, Controls }` must stay clear of the touch buttons; it steps GameplayNew |
| `CrossPlatform.Coverage`, `TouchParity`, `Glyphs`, `Hud.HudText` | every action reachable on keyboard, pad and touch (no keyboard-only InputConfig action) |
| `InputCamera.InputProcessor.spec:292,302` | **E and Z unbound** |
| `InputCamera.KeyBinds.spec:35` | **18 rows** |
| `InputCamera.KeyBindsRuntime.spec` | rebinding runtime |
| `UIKit.UiScreens.spec:38` | **21 screens** |
| `UIKit.Contracts.spec:70` | **13 wave-H RequestSchemas** (a new c2s request bumps it) |
| `UIKit.Integration.UiTemplatesLive.spec` | the screens move to UITemplates |
| `QA.Integration.RemoteFuzz.spec` | a template per c2s remote |
| `Data.KillRewards.spec` | kill rewards |

**Drafts**
- `StarterGui.UI.Drafts.GameplayHUDScreen_PreGameplayNew` (the V1 HUD; rollback target).
- `GameplayNewScreen_Import` (raw Figma 753:492).
- Older `GameplayHUDScreen_*` backups (Group307 … PreRedesign; see the 10-14 MAP §8).

**Rollback**
- `reference/gameplay_new_live/code/rollback.lua`: V1 back, GameplayNew to `Drafts.GameplayHUDScreen_GameplayNew`,
  `CoverParts` restored.
- `code/swap.lua` is the forward swap.
- Keys: `GameplayNewInput = false`.
- Features: `MeleeConfig` / `SlideConfig` `Enabled = false`, plus the emote switches.
- Rebinding: `KeyBinds.Enabled = false`.

---

## J. Touch and gamepad

**Touch**
- GameplayNew moves `GunSlots` to `TouchSlots = UDim2.fromScale(0.5 + 64/1920, 0.92)` (`GN:83, 1153`), about
  767–1282 × 929–1059 at 1080p.
- It hides Slot4 (`GN:1189`), the badges (KeyHints returns "" on touch) and WeaponName.
- GameplayScreen hides KeyBar and Controls (`GS:3744-3756`). The map card moves top-left.
- **Touch buttons** (`TC`):

| Button | Size | Offset | Line |
|---|---|---|---|
| FIRE | 180 | −266,−120 | – |
| SQUID | 130 | −441,−95 | – |
| JUMP | 130 | −91,−95 | – |
| BOMB | 116 | −441,−245 | – |
| SPECIAL | 116 | −91,−245 | – |
| RELOAD | 84 | −200,−272 | – |
| ZOOM | 84 | −330,−272 | – |
| MELEE | 84 | −200,−372 | `:116-121` |
| SLIDE | 94 | −91,−372 | `:123-128` |

- HUD buttons (`TC:192-223`):
  - SETTINGS and INSPECT (112 px, beside the map card);
  - EMOTE and BOARD (112 px, below the card).
- There is no touch Lobby.

**Gamepad**

| Input | Pad |
|---|---|
| Slots 1-3 | d-pad ← ↑ → |
| Cycle slots | RB |
| Special | Y |
| Melee | R3 ("RS" glyph on Xbox) |
| Slide | LB |
| Emote | hold d-pad ↓ |
| Inspect | tap d-pad ↓ |
| Reload | X |
| Grenade | B |
| Map | View |
| Settings | Start |
| Board, Lobby | **no pad button** (the caps hide) |

- **Every pad button is taken** (input CHANGES, `KH:38-40`). Word glyphs (DOWN / MENU / LEFT) look small in the caps.

---

## Conflicts and risks for GameplayHUDNew

1. **Ability keys X / G / Z**
   - X and Z are unbound on keyboard, but `InputProcessor.spec:302` pins Z unbound.
   - Adding actions means changes to InputConfig, KeyBinds (rows, MaxActions 24, `KeyBinds.spec` "18 rows"), Glyphs,
     KeyHints, HudKeycaps, TouchConfig and a pad button. **No pad button is free.** The Coverage rule forbids a
     keyboard-only InputConfig action.
   - **G is the grenade today.** Either the grenade becomes the G ability, or G gets a new meaning.
2. **Three abilities vs. what exists**
   - Only ONE ability exists: the loadout's Special, Tidal Slam or Ink Tempest. Abilities 2-3 are "SOON" (Rain Cloud /
     Splash) with no ids, behaviour or server code.
   - The Special lives in GunSlots **slot 4** (4 / Q / pad Y). Moving it to an ability slot frees "4", but
     `UI.Layout.spec` and `HudCues` pin "4".
3. **10 s ability cooldowns need the server**
   - Today the only ability cooldown is SpecialService's 5 s lock (one `Lock.Seconds` for every special).
     `SpecialLockedUntil` is replicated and enforced in `submitUse` (`SPS:715`).
   - A 10 s or per-ability cooldown means one of:
     - a per-special `Lock.Seconds` in SpecialConfig plus SpecialService;
     - for the grenade, a new BombService check plus a new record attribute (today only ink 50 and 0.25 s spacing);
     - for new abilities, a new service and remote. That adds a RequestSchemas entry (bumps the
       `UIKit.Contracts` 13), a RemoteFuzz template and SecurityConfig.
   - The HUD should count down from a ServerTime attribute, as Slot4's `Lock` does.
4. **3 weapon slots vs. 4.** GunSlots has 4 (slot 4 = Special). The new design shows 3, and slot 3 = Utility is
   Grenade or RPG. If the grenade goes to G, slot 3 is RPG-or-empty for most loadouts.
5. **Key-hint clashes**
   - **"Drop B":** B = Emote (InputConfig, KeyBinds row, touch EMOTE). No client Drop action exists; only CTF's
     server-side `RequestObjectiveAction "DropFlag"` does.
   - **"Menu M":** M = Map hold, and the design's own MAP card also says M. Settings is **K**, which is reserved in
     KeyBinds.
6. **Rows the new design drops**
   - Gone: Reload R, Emote B, Settings K, Slide C, Inspect V, Lobby L (rows and clickable buttons), the player plate
     (avatar, name, CRITICAL HEALTH!), the kill feed (top right) and the "TDM 5v5 / First to N!" line.
   - Specs and other code still expect several of them: `GameplayNew.spec` paths, `TouchLayout` parts,
     `HudKeycaps` 14 caps, InkWarning copying `Actions.ReloadKey`, and QuestCompletedScreen `CoverParts` naming
     `Top.Score / Clock / GameInfo / Ally / Enemy`.
7. **Roster: 6 + 6.** GameplayNew ranks 5 per team (`KillBarModel.rank(..., 5)`). TestingMap is 10v10, so 6 cards
   still can't show everyone; the viewer keeps the last slot with their real rank ("#10" in the Figma). Card HP bars
   exist (enemies only within 4 s of a hit).
8. **Rarity data gap**
   - Guns have no rarity. The only tiers are price tiers in EquipViewV2 and LoadoutModel, plus skin rarity in
     Rarity.lua.
   - The two colour sets disagree on Legendary: coral red (Rarity.lua) vs gold (TIER_INK / Figma).
   - The HUD must pick a source: the held gun's price tier, or the equipped skin's `ItemCatalog.Skins[...].Rarity`
     via `Store.Skins[ActiveSlot]`. It must also decide what "Assassin's Talon" is: a skin name or a new gun name.
9. **Coins feed numbers.** The Figma shows +75 / +25. The game pays 5 / 3 (+5 Dominating, +3 Assist), with the "+Np"
   format, and CombatTextScreen is its own ScreenGui (DisplayOrder 9). Restyling it touches CombatTextScreen, not
   GameplayHUDScreen.
10. **Version line.** It exists only in SettingsInkShot. It shows a country **code** ("US"), not "United States"; the
    server region is impossible to get. Moving it to the HUD needs a per-second ping read and the async country call.
11. **"Pink Took Your Flag!".** Server texts are fixed ("FLAG TAKEN!"). The HUD must compose the line from
    `TeamId` / `FlagTeamId` and the palette ink names, which TeamConfig has.
12. **Swap mechanics**
    - Keep the ScreenGui name `GameplayHUDScreen`. A new name bumps `UiScreens.spec` (21), `Keys.UiScreens`,
      ScreenPolicy, `Contracts.spec` and `UiTemplatesLive`.
    - MatchHud binds GameplayNew only on `Layout == "GameplayNew"`, and `HudV1Template` redirects V1 specs only for
      that value. A new `Layout` value needs a new branch in both, plus a new binder (the roblox-ui-go-live dispatcher
      pattern).
    - GameplayScreen must keep finding KillFeed, Crosshair, Minimap and Overlays. It already tolerates a missing
      `Top.Roster`.
13. **Clickable slots on PC.** The cursor is locked in Gameplay. Clicks work only while Left Alt is held, which frees
    the cursor and suppresses Fire.
14. **Unverified (Studio offline):**
    - the live template's exact current tree, attributes and rects;
    - any edit after 10-15 17:46;
    - that SpecialService's admin "after" copy is what is live;
    - that M13 modules (KillRewards, CTF, HudCallouts, CombatTextScreen) are unchanged since 10-13.
