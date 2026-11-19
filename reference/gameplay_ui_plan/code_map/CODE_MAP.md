# Code map: the GameplayShowcase board vs the live match HUD (FinalV4)

Read-only pass, 2026-11-18. Nothing in Studio or in the project was changed; this file is the only thing written.

## 0. Sources (read first)

- **Studio was closed.** `list_roblox_studios` returned no Studio at the time of this pass, so nothing was read live.
- **Code = the whole-place snapshot of 2026-11-14 02:36Z** made by the audit's dead-code scan:
  `reference/audit_cleanup/dead_code/dump/`. All 1,987 scripts were checked by bytes + checksum when it was taken
  (`dead_code/REPORT.md` "Method"). `dump/tree.json` maps each Studio path to `dump/src/s<checksum>_<bytes>.lua`;
  `dump/extras.json` holds the attributes of every script's ancestors (that is where the live template's attributes
  below come from). "Line N" below = the line in that snapshot file.
- **After the snapshot:** audit rounds 7-8 (11-14 03:51-04:34Z, `reference/audit_cleanup/audit-hud-ui/CHANGES.md`
  "Round 7" / "Round 8") changed GameplayHUDNew (a `TopBarClear` switch, OFF), ServerStatus (phone placement keeps its
  offsets) and teardown / `Destroy` paths (MatchHud, GameplayScreen, CombatTextScreen, MatchEndShow ...). None of that
  changes a fact in this file. The builds after that (Weapon Loadout, Select A Mode, Inventory tabs, Pick A Map, Party
  Invite, 11-17/18) are lobby screens; no local record shows a match-HUD code change after 11-14. Re-check checksums in
  Studio before building (e.g. MatchHud was 2728395085 after round 8, per that record).
- **The live template** `StarterGui.UI.GameplayHUDScreen` (extras.json): `Version = "FinalV4"`, `Design = "Final"`,
  `Layout = "GameplayHUDNew"`, `AmmoCount = false`, `TeamColors = true`, `BigRows = 1.25`, `Redesign = true`,
  `HpBar = "Figma 1042:600 in the old bar's box (2026-10-18)"`. Its parts: `Tests.Hud.FinalHud.spec` KEPT / NEW lists
  (snapshot lines 88-134), the build records named in each section, and the live capture of 2026-11-10
  `reference/gameplay_showcase/build/captures/live_cards_status.jpg` (HP bar "200/200" bottom left, kill feed above it,
  ability row bottom centre, gun cards 1/2/3 + "Ink Burst Rifle" + key pills bottom right, round map top left, Points +
  clock + top 10 top centre, status row + kill counter top right).
- Memory notes were used only as pointers; where they disagree with code it is said below.

Snapshot files of the modules cited (`C.` = `StarterPlayer.StarterPlayerScripts.Client.Controllers.`):

| Studio path | snapshot file (`dead_code/dump/src/`) |
|---|---|
| ReplicatedStorage.Shared.Types.Keys | s2950668167_20514.lua |
| ReplicatedStorage.Shared.Config.PlayerConfig | s2542188683_21764.lua |
| ReplicatedStorage.Shared.Config.BalanceConfig (+ .Paths) | s1070565920_11910.lua (+ s3539763041_14977.lua) |
| ReplicatedStorage.Shared.Config.WeaponConfig | s3220521057_36297.lua |
| ReplicatedStorage.Shared.Config.InputConfig | s3571600716_20692.lua |
| ReplicatedStorage.Shared.Config.MeleeConfig | s904687654_4464.lua |
| ReplicatedStorage.Shared.Config.CrosshairConfig | s2892894915_21228.lua |
| ReplicatedStorage.Shared.Config.MatchEndConfig / MatchConfig | s4095835505_7203.lua / s4154318922_9588.lua |
| ReplicatedStorage.Shared.Config.QueueConfig / RotationConfig | s721448806_31132.lua / s759231629_8397.lua |
| ReplicatedStorage.Shared.Config.FXConfig | s4142395065_36635.lua |
| ReplicatedStorage.Shared.Weapons.Arsenal / WeaponSlots | s4167421174_15816.lua / s3250433720_8547.lua |
| ReplicatedStorage.Shared.Types.Match | s312738944_12527.lua |
| ServerScriptService.Server.Services.DamageService.DamageModel | s851573451_43874.lua |
| ServerScriptService.Server.Services.WeaponService | s404289208_112041.lua |
| ServerScriptService.Server.Services.MatchService.MatchMachine | s1565827525_153298.lua |
| ServerScriptService.Server.Modes.DuelMode / TeamDeathmatchMode / CaptureTheFlagMode / FreeForAllMode / TurfWarMode | s1462625104_17672 / s1316866782_12005 / s4107665368_13712 / s3191098938_12992 / s383816994_10945 |
| C.UIController.MatchHud / .Store / .RoundEnd | s28609225_165363 / s1225878044_23219 / s1583348558_40107 |
| C.UIController.MatchHud.Models.AmmoModel / DamageArcModel / InkWarningModel | s4060081594_2379 / s790706879_9390 / s3441667337_4329 |
| C.UIController.MatchHud.Screens.GameplayHUDNew | s816128839_64802.lua |
| ... .GameplayHUDNew.Cards / .Final / .Final.Goo / .Final.Announce / .Trythis | s1570574898_58857 / s998270947_36534 / s255739928_21686 / s262679946_118586 / s188653275_52460 |
| ... .Screens.GameplayScreen / .HitInk / .StripFeed | s90158967_105781 / s1207056114_28501 / s3442996267_62109 |
| ... .Screens.HudCallouts / DamageArcs / CrosshairRig / CombatTextScreen / InkWarning | s3733859118_60550 / s698360684_19196 / s751885590_94142 / s1382609662_100352 / s2975862384_6273 |
| C.FXController / .ScreenFx / .FeedbackMap | s3342032859_99782 / s4002631345_8387 / s246409121_11009 |
| C.WeaponController / .AutoReload | s2950586312_109689 / s1724146451_1974 |
| C.MatchTripController | s658434856_53021.lua |

---

## 1. Health

### Where HP lives
- `ReplicatedStorage.Combatants.<CombatantId>` (a Folder per combatant) attributes **`HP`** and **`MaxHP`** (numbers,
  written only by the server): `Shared.Types.Keys` CombatantAttributes, lines 22-23.
- Writer: `DamageService.DamageModel._publish` (lines 526-549): `setIfChanged(folder, HP, ...)` / `MaxHP`. Continuous
  changes (regen, enemy ink) are throttled to `PlayerConfig.Health.ReplicationInterval` = 0.1 s (except the write that
  reaches full); damage writes at once. HP is fractional while regenerating; the HUD rounds it.
- Client: `MatchHud.Store` Combatant fields `HP`, `MaxHP` (Store lines 54-55), copied from the record.

### Max HP
- **200 for every combatant in every mode.** `PlayerConfig.Health.Max = 200` (PlayerConfig line 21), set by
  `BalanceConfig.Rules.HP = 200` (BalanceConfig line 21; `Paths` "Rules.HP" -> PlayerConfig `Health.Max`).
  `DamageModel.Track` gives each record `MaxHealth = HEALTH.Max` (line 392); nothing else writes `MaxHealth`.

### Can HP go above max? No.
- `DamageModel.Heal` clamps to `MaxHealth` (line 963), `_stepRegen` clamps (line 1051), `ResetHealth` = full (line 980).
  No game code calls `DamageService:Heal`; only the admin `heal` command (ResetHealth).
- **Overheal: not found** (no "overheal" anywhere). **Shield HP: not found** ("Shield" in code = spawn-protection
  visuals: the FFA ForceField bubble, `FpsViewModel` SpawnShield).
- Damage-reducing states that do exist (none adds HP, none has a HUD readout): modifiers `SpawnProtected`,
  `Invulnerable`, `Armored` (`Types.CharacterState` lines 70, 232; `DamageModel._armoured` line 662). `Armored`
  multiplies incoming damage: Tidal Slam while leaping, `BalanceConfig.TidalSlam.Armor = 0.5` (-> SpecialConfig
  `Specials.TidalSlam.ArmorMultiplier`, fallback 0.25), `Invulnerable` 0.15 s after landing. Spawn protection 1.6 s
  (`Rules.SpawnProtection`); FFA 3 s that ends on attack (FreeForAllMode line 81). TDM / CTF bases shelter.

### Regen
- `PlayerConfig.Health` (lines 20-27, numbers set by BalanceConfig Rules lines 24-26): **RegenDelay 1.3 s** after the
  last damage, **RegenRate 44 HP/s**, **RegenRateSubmerged 120 HP/s** (swimming in own ink on the ground; wall swimming =
  44). No regen in Locked states (Super Jump, specials) (DamageModel header lines 25-27). A new life = full HP.
- Enemy ink (`PlayerConfig.EnemyInk`, lines 39-50): 40 HP/s, at most 80 per exposure (budget recovers 60/s off ink),
  never below 1 HP; it holds the regen timer (RegenBlockTime 0.4 s).

### Does FinalV4 draw an HP bar / number? Yes.
- Template `Screen.Player`: section (16.5, 973.5) 395 x 45 design px (1920 x 1080), AR 8.78, a 2.5 px black outline
  reaching (14, 971) 400 x 50 (`reference/gameplay_hud_new/build/lead/CHANGES.md` "The Figma HP bar" + "The HP bar back
  in the old bar's box"; builder `gameplay_hud_new/build/lead/code/fix7.lua` lines 103-150). Children: `Track` (black
  pill, UICorner 0.5, outer UIStroke), `Trail` (GHOST `#F4FFD0` at BackgroundTransparency 0.5), `Fill` (white pill +
  UIGradient `#DAFA19 -> #6AF105`, inner white stroke at 40 %), text frames `Cur` / `Slash` / `Max` (25 px, each with a
  black `Shadow` copy + `Glow` UIStroke). It reads "200/200" (11-10 capture). `Tests.Hud.FinalHud` pins Player.Track /
  Trail / Fill.
- Binder: `GameplayHUDNew` `stepPlayer` (lines 959-1027), constants lines 110-135:
  - fraction = clamp(HP, 0, MaxHP) / MaxHP (MaxHP 0 -> 200); dead = 0. Fill width = fraction from the track's left edge
    (round end kept). A drop shows at once; a heal rises at max(1.2, diff x 8) per second.
  - **Trail = the live "missing health" chunk:** on a hit it holds `TrailHold` 0.35 s, then drains at `TrailRate`
    1.3 bar-widths/s down to the fill. Pale, temporary, not red; the empty track behind it is black.
  - Fill colour (`fillColors` / `healthColor`): the Figma lime at >= 80 %, blending below 60 % to `HealthStops`
    (0 `#E22842`, 0.2 `#F44E34`, 0.4 `#FF962C`, 0.6 `#FAD640`, 0.8+ `#9AFB4A`).
  - Number: `Cur` = round(HP) (during the entrance "pour": max x shown), `Max` = 200. At <= 30 % (`CritAt` 0.3) Cur
    pulses x1.06 (7.5 rad/s) and the fill brightens (0.1 + 0.1 sin 8t). A hit kicks Cur x1.12 over 0.3 s and shakes the
    bar 5 x 4 design px for 0.22 s. Entrance / respawn: HudMotion pose + pour "Health". Hidden under the open big map.

### Hurt / low-HP effects for the local player (all live)
1. **Hit goo (HitInk)** - `GameplayScreen.HitInk` (header lines 1-37, constants 46-62), fed by MatchHud's `DamageTaken`
   branch (MatchHud lines 2454-2486 -> `GameplayScreen:OnDamaged`): a runtime copy of `Screen.EnemyInkBorder`
   ("HitInkBorder") in the shooter's ink, masked to the screen edge facing the shooter; in 0.06 s at x1.12 -> x1, held
   0.1 s, out over 0.6 s; opacity 0.55 + damage / 90 (max 1); 8 droplets fling in (life 0.85 s); 3-6 drops fall.
   Switches on `Screen.EnemyInkBorder`: `HitGoo` / `InkDrops` = false.
2. **Damage-direction arrow** - `MatchHud.Screens.DamageArcs` drawing `Screen.IncomingShot.Indicator`
   (rbxassetid://102899816913544): one arrow per source (max 6) on a ring `RingRadius` 67.5 design px around the
   crosshair, tinted in the attacker's ink, JellyPop 0.55 -> 1.08 -> 1; stays `Linger` 6 s at 80 % after the latest
   hit, then `Fade` 0.55 s; follows the attacker live for `Track` 2 s; fades in 0.35 s when the attacker is splatted
   (`DamageArcModel` lines 54-68; checked live in STRIP.md stage 2).
3. **Low-health edges** - `Overlays.LowHealthEdge` (sibling of `Screen`; bands Left / Right / Top / Bottom in
   `#AA0C2C`, UIGradient 0.45 at the edge -> clear; built by `reference/hud_redesign/code/template/build_draft.lua`
   lines 460-486). `GameplayScreen` (lines 1480-1483, 1627-1640, stepAimHealth): shown at <= 30 % HP while alive,
   opacity (0.32 + 0.22 x depth) x (0.75 + 0.25 pulse), pulse 7.5 rad/s, band transparency = 1 - alpha / 0.55; hidden
   above 30 % and while splatted. Seen live 10-30 (STRIP.md 8b: shown 2.10-3.57 s at 50 HP).
4. **Screen grade + shake** - `FXController` onDamageTaken (lines 1312-1326): `ScreenFx:HurtPulse` = a ColorCorrection
   contrast pulse (`FXConfig.Screen.HurtPulse` Contrast 0.12, falling linearly to 0 in 0.25 s; strength
   clamp(damage / 60, 0.1, 1)); only on quality tiers with `ScreenGrade` (Medium / High; FXConfig lines 146/162/178).
   Camera shake for hits >= 40: clamp((damage - 30) / 220, 0, 0.4), plus an FOV punch -0.6 (FXConfig `Shake` lines
   694-704; `FeedbackMap.hurtShake` lines 92-97).
5. **In enemy ink:** `Screen.EnemyInkBorder` (the death screen's goo border in the enemy's ink: lands x1.3 -> x1, fades
   in 0.12 s, leaves over 0.6 s growing to x1.05; breathes, drips) - GameplayScreen header ~line 1454; HitInk.

**What replaced the "DamageArcs ink crescent":** nothing new. Cleanup stage 2 (2026-10-28,
`reference/final_gameplay_hud/build/cleanup/STRIP.md` "Stage 2") deleted the 10-04 crescent from DamageArcs
(25507 -> 19196 B; 19196 / 698360684 is still the snapshot's DamageArcs). The crescent only ever drew on templates
WITHOUT `IncomingShot.Indicator`; the live template has carried that arrow since 10-06, so the arrow (item 2) was
already the live look and stayed "write for write". (Separately, the old V1 `HealthBar` in GameplayScreen - damage ghost,
hit line, HP number, heal shine - went in stage 8b, 10-30; the HP bar above is the only one.)

---

## 2. Weapons and ammo

### Slots and keys
- **3 weapon slots**: 1 Primary, 2 Secondary, 3 Utility (`Shared.Weapons.WeaponSlots` header; Keys `ActiveSlot`
  "number 1-3"). Defaults InkAK / InkPistol / InkGrenade (WeaponConfig `Framework.Slots.Defaults`, line 150). The
  loadout also picks a Special (the X slot). Utility holds the Ink Grenade (thrown, no magazine) or the Ink RPG.
- Keys (`InputConfig`; the module's attributes `GameplayNewInput = true`, `HudNewInput = true` per extras.json):
  - `Slot1/2/3` = **1 / 2 / 3** (pad d-pad left / up / right), lines 259-303; mouse wheel cycles both ways, pad RB cycles.
  - `Reload` = **R** (pad X, touch RELOAD), line 305. `Inspect` = **V** (pad d-pad down), line 327.
  - `SubWeapon` = **G**, hold to aim / release to throw; with an Ink RPG utility it picks slot 3 (pad B), lines 135-143.
  - `Special` = **X** (pad Y), lines 147-157. Ability 2 = **Z** (SOON, unbound: GameplayHUDNew KEY_FALLBACK line 161).
  - `Melee` = **F** (pad R3, touch MELEE), lines 355-358. `Slide` = C / LeftCtrl (pad LB). `Emote` = B. `Map` = M.
  - Free in gameplay: Q, E, 4 (4 = Super Jump pin 4 only while the map is held; Q / E are only tab keys in menus:
    Settings, Party, the Equip loadout). Players can rebind (Shared/Input/KeyBinds).
- Switch time 0.3 s (`BalanceConfig.Rules.SwitchTime` -> WeaponConfig `Framework.Slots.SwitchTime`).

### Magazines, reload, reserve
- Record attributes, **active slot only** (Keys lines 54-58): `ActiveSlot`, `Ammo` (rounds in the active magazine),
  `MagSize`, `Reloading` (bool), `ReloadEndsAt` (ServerTime). Store mirrors them (Store lines 69-75) plus `Weapons`
  ({[1..3] = item id}) and `Skins`. Inactive slots' rounds are **not replicated**; the client predictor
  (`WeaponController` ArsenalPredictor on `Shared.Weapons.Arsenal`) holds every slot's rounds (`Arsenal.GetAmmo(a, index)`),
  but `WeaponController:GetAmmo()` returns the active slot only (WeaponController lines 2488-2495).
- Per gun (BalanceConfig = the live numbers, its attribute `Enabled` is unset = on; WeaponConfig `Magazine` blocks at
  lines 202 / 258 / 390 / 458 / 517 / 575 are the fallback with the same values):

| Gun (tier) | MagSize | Reload (s) | Ink per round | Other |
|---|---|---|---|---|
| Ink AK (Common) | 30 | 1.6 | 1 | FireInterval 0.1 |
| Ink Burst Rifle (Uncommon) | 24 | 1.8 | 1.25 | 3-round bursts |
| Ink Shotgun (Rare) | 6 | 2.2 | 5 | 8 pellets |
| Ink Sniper (Epic) | 5 | 2.4 | 6 | charge 0.65 s, bolt 0.35 s |
| Ink Pistol (Common) | 12 | 1.1 | 1.5 | semi-auto |
| Ink RPG (Legendary) | 1 (WeaponConfig line 575) | 2.0 | 25 | `Cooldown` 8 s after each rocket |
| Ink Grenade (Common) | no magazine | - | InkCost 50 | `GrenadeCooldown` 10 s |

  Passives change some (BalanceConfig Passives lines 224-266): AK Deep Mag +6, Pistol Extended Clip +4, AK Quick Mag
  x0.85 reload, RPG Hot Loader x0.85 ...
- **Reserve: there is no reserve ammo; the ink tank pays.** A reload costs InkPerRound x the missing rounds and adds
  min(missing, ink / InkPerRound) rounds (partial when low) (Arsenal header lines 14-20). Tank: `Ink.Max` 100, refills 42/s
  swimming, 9/s standing after 0.9 s, 4.5/s as an exposed squid (PlayerConfig `Ink`). So the reserve is finite at any
  moment but refills; "infinite" is not in code. The HUD's reserve number would be floor(ink / InkPerRound)
  (`AmmoModel.reserve`).
- **Auto-reload when empty: yes.** An emptied magazine starts reloading `AutoReloadDelay` 0.2 s after its last shot
  (`Rules.AutoReload` -> WeaponConfig `Framework.Magazine.AutoReloadDelay`; server WeaponService `autoReload` line 1501;
  client `WeaponController.AutoReload`: also an empty gun switched into hand, retried while the tank can't pay). An empty
  trigger clicks (EmptyClicked) and reloads. Manual: R. A switch cancels a running reload.
- **"Guns top up when you stop firing": yes, live.** `Arsenal.TopUp`, run by WeaponService every Heartbeat (lines
  2050-2080): once the gun in hand has fired since it came into hand and then not fired for `TopUpDelay` 0.5 s
  (`Rules.TopUpDelay` -> `Framework.Magazine.TopUpDelay`), it gains a round every ReloadTime / MagSize s (a full magazine
  in one reload time), each paid InkPerRound by `AddInk(-cost)` (the tank's refill delay is not restarted). No reload
  state (nothing says RELOADING), a shot stops it, a gun switched into hand keeps its rounds until it fires, each slot
  keeps its own rounds, a respawn refills all (Arsenal header lines 21-30). Note: the "idle top-up is gone" lines in
  `WeaponController` / `AutoReload` are about the old 10-08 idle RELOAD, not this 10-12 TopUp.

### The live gun card row (FinalV4)
- Template `Screen.GunSlots`: box 553 x 134 at (1338, 882), `SlotStyle = "Cards"`, `CardLook = "Frames"`; `Slot1-3`
  ImageButtons with `Square.Face` / `Held` faces (Back, MainShadow, Main, Shade, Texture, TextureShade, CornerBand,
  CornerTri, Sparkle1-4, Sheen, Flash, BandFill), `Render` (the live 3D gun with its skin, `GunShadow`), `Title` (hidden:
  `ShowTitles` false), `Badge` (Plate + Key). Sizes idle 115 / held 144 px, gap 20, right edge x 1883, bottom y 1016
  (Cards lines 82-110). Tier paint: Common grey, Uncommon green, Rare blue, Epic purple, Legendary orange
  (`Cards.Frames.Tiers`). Idle cards' guns at 50 % (`IdleGunFade`).
- **Badge = the slot key "1" / "2" / "3"** (pad: d-pad arrows; hidden on touch). **No ammo on any card.**
- Binder `GameplayHUDNew.Cards` (header lines 1-76):
  - W1 entrance: each card rises 36 px and pops 0 -> 1.12 -> 1 (0.28 s, 0.07 s apart); badges pop x1.2 0.1 s after
    their card; the name stamps x1.5 -> 1 (0.2 s) at +0.42 s with a 0.3 s glow sweep. W7 respawn = W1 at 0.6x.
  - W2 switch: sizes on a critically damped spring (K 420); the new held card pops x1.06, its face cross-fades 0.12 s,
    the frame unfolds from x0.92, the gun hops 6 px / 8 deg (outBack 0.3 s), a shine sweeps 0.35 s, the badge sinks 2 px
    and pops x1.2; the old name drops 8 px and fades 0.08 s, the new one stamps x1.25 -> 1 (0.18 s).
  - W3 shooting: nothing.
  - W4 reload (Store `Reloading` / `ReloadEndsAt`): a white fill runs along the held card's strip (Frames look: near
    its bottom) over the reload, the gun dips 3 px; at the end the band flashes 0.2 s, the gun springs back, the card pops
    x1.04 (X3: the overlay flashes too).
  - W5 a gun / skin change: flip 0.3 s, swap at half way, pop x1.08.
  - W6 refused (empty slot / not alive): shake +-3 px 0.3 s, red flash 0.35 s, badge flash, error sound.
  - W8 Epic / Legendary sheen every 3 s (0.6 s). W9 pad badges flip (0.22 s) to d-pad arrows; touch: row at
    `TouchSlots` (0.5, 0.925), badges and name hidden, a tap picks a card.
  - GameplayShowcase extras (`stepFaceFx`): X1 selected = overlay flash x2.8 (0.5 s), corner accent grows (outBack
    0.28 s), sparkles burst x2.2 (0.45 s); X2 held = overlay swells +35 % over 2.6 s, sparkles twinkle.
- `GunSlots.WeaponName`: per-tier states `<Tier>.Bar / Text`, `GradientFit` (tier gradient across the words, 11-07),
  ends 8 px left of Slot1, hidden on touch. **Text = the item's Catalog name** ("Ink AK", "Ink Burst Rifle", "Ink
  Sniper"; `GameplayHUDNew.itemName` lines 260-279). Class names like "Assault Rifle" exist only in the lobby:
  `LobbyController.WeaponsModel.Classes` (InkAK "Assault Rifle", InkBurstRifle "Burst Rifle", InkShotgun "Shotgun",
  InkSniper "Sniper", InkPistol "Pistol", InkGrenade "Grenade", InkRPG "Launcher").

### A big ammo count today: hidden
- `GameplayScreen` makes a runtime copy of `Crosshair.Points` for **"28 | 90"** (`AmmoModel.text`: Ammo | floor(ink /
  InkPerRound); red when Ammo <= max(1, floor(MagSize x 0.25))), but the template's **`AmmoCount = false`** hides it
  (GameplayScreen line 430 and lines 1281-1296). No ammo number is drawn anywhere on FinalV4.

### The crosshair "ink arc" (the ammo gauge)
- `CrosshairRig` draws the Figma ink arc right of the NewCrossHair (`CrosshairConfig.Arc` + `New.ArcOffset`), filled from
  its bottom end up, in the team's ink. Value (GameplayScreen lines 1185-1280):
  - gun with a magazine: **Ammo / MagSize** (eased at 12/s); during a reload it rises from where it was to
    `TankReadyLine` 0.82 by `ReloadEndsAt`, then tops to full when the rounds land;
  - slot without a magazine (the grenade): **Ink / MaxInk** (predicted ink);
  - low (Ammo <= max(1, floor(MagSize x 0.25)), or ink <= 25 %): pulses toward red;
  - shows while the gun is used, fades `TankIdle` 2 s after the last shot / reload (stays while refilling).
  - Extras (CrosshairRig header "I1-I5"): a pale ghost of what was just spent, bubbles off the arc while it rises (top-up,
    reload, swim), a shine + x1.1 pop when full, a refused press shakes it and flashes the empty part red twice. Tilts
    +-20 deg with the rig in squid form.
- `InkWarning` beside the arc (`InkWarningModel`): "RELOAD" + the device's key cap (magazine empty, tank holds rounds, no
  reload running), "NO INK" in red (can't fire or reload). Low ink has no text (since 10-12).

### "F Quick Utility": what F and the utility are today
- **F today = Quick Melee** (`InputConfig` Melee lines 355-358; `MeleeConfig` header: 70 damage, reach 2.6 studs, 60 deg
  half-cone, wind-up 0.25 s, cooldown 0.9 s, no ink, kid form only; module attribute `Enabled = false` = rollback). It has
  **no HUD hint or cooldown** on FinalV4 (the old Quick Melee hint was retired in cleanup stage 8b).
- **The live quick utility is G** (`SubWeapon`: quick grenade, or the Ink RPG's slot). It shows twice on FinalV4: the
  ability row's G slot (cooldown liquid over `GrenadeLockedUntil`, section 6) and the key pill `KeyBar.GrenadeBtn`
  "G Grenade" (its letter's light refills from the bottom over `GrenadeLockedUntil`, flashes and pops when ready, shakes
  red when refused: Trythis header H4).
- Today's key row (`KeyBar`, `HintLook = "Pills"`): **K Settings, TAB Leaderboard, G Grenade, V Inspect** (`LastPill =
  "Inspect"`, weapon inspect 2026-11-10, `reference/weapon_inspect/build/hud/CHANGES.md`; `LobbyBtn` kept hidden for
  `LastPill = "Lobby"`). Pad: MENU / B / d-pad. Hidden on touch. H7 hover rim, H8 press splat (left end, 0.16 / 0.35 /
  0.25 s). The 11-10 capture still shows "L Lobby" (taken before the Inspect pill).
- So "F Quick Utility" = either the G grenade pill relabelled / rebound (F is taken by melee) or a new utility action:
  the user's pick.

---

## 3. Rounds

### Which modes have rounds inside a match: only Duels
- `ServerScriptService.Server.Modes.DuelMode` (header lines 1-34, RULES lines 82-90): 1v1-4v4; **duel clock 5:00**
  (Duration 300); **rounds of 60 s** (`RoundDuration`); **first to 3 round wins** (`RoundsToWin` = ScoreLimit; best of 5).
  - In a round respawns are OFF. A side with nobody alive loses ("Elimination"); both wiped on one server step = drawn
    ("Trade"); at 60 s the side with more living fighters wins ("Time"), equal = drawn. Drawn rounds score nothing.
  - Between rounds: 4 s intermission (respawns ON, 2 s delay; the next round starts when everyone is back, at most 12 s);
    survivors are sent back to base.
  - At 5:00: most round wins ("Most rounds"); a tie -> sudden-death overtime, the next round win decides; still tied at
    the cap = draw ("Tie"); a side with no members forfeits. Team scores during the duel = round wins.
- Duel events (every client; `MatchMachine` context `Announce` lines 3938-3950 -> `Notify { Kind = "Banner", Text, Data }`):
  - round start: `Data.Id = "RoundStart"`, `Round`, `Text = "ROUND n"`, `Duration = 60` (startRound, lines 180-200);
  - round end: `Data.Id = "RoundOver"`, `Round`, `WinnerTeamId` (0 = drawn), `Reason`, `Text = "ROUND OVER!"` or
    `"ROUND DRAW!"` (endRound, lines 202-226);
  - round wins also arrive as `MatchScoreUpdated` team scores; the round list only in the results:
    `ModeData = { RoundsToWin, RoundDuration, TeamSize, RoundWins = { a, b }, Rounds = { { Round, WinnerTeamId, Reason,
    Duration } }, Overtime, ForfeitTeamId }`.
- **Not found:** a replicated round number / round phase attribute (DuelState is server-only), "match point" (no code,
  no string), "ROUND WON" / "WON" text, any `OnRoundEnd`. The client does know `Store.Match.ScoreLimit`
  (MatchStateChanged `Data.ScoreLimit`; Store lines 88, 568-569) and `Store.Match.TeamScores`, so "match point" and
  "won / lost" could be derived on the client from those plus `RoundOver.WinnerTeamId` vs the viewer's team.
- Every other mode is one round per match (TDM, CTF, FFA, Turf War, Gun Game).
- **Name traps:** "Round" also means the lobby rotation's match (`Store.Rotation.Phase == "Round"`, `RoundEndsAt`), and
  the client module `MatchHud.RoundEnd` is the **match-end** sequence (Ending -> Results show), not Duel rounds. Admin
  `startround` / `endround` are rotation matches.

### Match phases and attributes
- `Types.Match` line 22: `Waiting | Lobby | Loading | Intro | Playing | FinalPhase | Ended | Results | Resetting`
  (ReplicatedStorage attribute `MatchPhase`; `Shared.Modes.MatchPhases`: live = Playing + FinalPhase; controls locked in
  Loading / Intro / Ended / Results / Resetting). FinalPhase = the last `DefaultFinalPhaseDuration` 10 s (MatchConfig
  line 107). Other ReplicatedStorage match attributes: `MatchId`, `ModeId`, `MapId`, `PhaseEndsAt`, `MatchEndsAt`
  (Keys `MatchAttributes`). Overtime: `Store.Match.Overtime` + `OvertimeStartedAt` (MatchStateChanged; cap = the
  rotation's `OvertimeMax` or `MatchConfig.Overtime.MaxDuration` 300 s). Match servers also set ReplicatedStorage
  `RoundCountdown` "Waiting" / "Running" for the 10 s loadout count before the first Intro (memory round-countdown).

### What the HUD shows today at a round end (Duels)
- **Trip stamp (match servers only)** - `MatchTripController` (lines 13-15, 85-86, 428-470, 560-600, 622-647,
  1112-1123): its own ScreenGui (DisplayOrder 56) stamps **"ROUND n"** (FredokaOne 140 px) over a team-ink splat at
  (960, 478) (700 px box, the splat turning -14 -> -8 deg), then **"GO!"** (170 px) `RoundBeforeGo` 1.15 s later; it dries
  `GoHold` 0.85 s after GO!. Round 1: ROUND 1 just before the round goes live, GO! when it does.
- **Band rows** - MatchHud `toastFor` (lines 2269-2287) hands Banner texts to `ShowCallout("Toast")` (lines 3375-3405) ->
  `HudCallouts:Notify` -> on the Splat band a "Notice" row of `Final.Announce` (HudCallouts `startCallout` lines 885-895):
  **"ROUND 1", "ROUND OVER!", "ROUND DRAW!"** on the lime splat band (55 px white words, 5 px outline, tilt -4.24 deg,
  giggle 7.5 deg at 5 Hz for 0.75 s). The text never says who won. Code reading, not seen on screen: the trip stamp and
  the band row both react to the same RoundStart banner.
- Sound: `AudioCues` RoundStart -> "GoHorn", RoundOver -> "TimesUp" (lines 45-46). The winner's Points splat goes +1
  (S2, section 5).
- **No round clock and no intermission countdown:** the Final clock shows the whole duel's time
  (`GameplayScreen.remaining` lines 691-712 reads MatchEndsAt / PhaseEndsAt). The "DuelModel" round clock that a
  DuelMode comment (line 193) mentions does not exist on the client (not found).

### What the HUD shows at the match end (every mode)
- `MatchHud.RoundEnd` (header lines 1-50), `Models.ResultsTimeline` (lines 9-23), `MatchEndConfig` (lines 18-115):
  - **MatchPhase Ended:** "TIME'S UP!" (time ran out) / "FINISH!" (score limit, sudden death) stamped big at the centre
    on a splat in the leading team's ink (grey for a tie), the world dimmed, the TimesUp sting. The HUD may stay up to
    `ENDING_MAX` 6 s (MatchHud lines 242-245).
  - **Results phase, 20.35 s** (= RotationConfig `ResultsDuration`; Timeline MvpLength 6.2 + JudgeLength 6.5 +
    LineupLength 7.65), parts joined by **SplatWipe** (`Wipe = "Splat"`: cover 0.3, hold 0.15, reveal 0.6 s):
    (1) the MVP shot (MatchEndShow + MVPWinnerScreen "MVP: name", "Score: n"); (2) the team bars on JudgingMeterScreen,
    stamp "<TEAM> WINS!" / "IT'S A TIE!", units KILLS / FLAGS / ROUNDS / % by mode, skipped without two teams (FFA, Gun
    Game); (3) the Top 3 (Top5PlayersScreen Version "Top3", `LineupStyle = "Top3"`). Then the map vote, or RETURNING TO
    LOBBY on a match server. The VICTORY! / DEFEAT / DRAW! board is retired (`Board = false`). MVP score = 100 K + 50 A
    + 300 flags - 25 D, floor 0 (`MatchEndConfig.Score`).
  - The match HUD's layer is off while the results show (`MatchHud` layers, lines 2578-2595).

### Modes and win rules
Matchmaking playlists use the mode defaults (QueueConfig playlists `Duration = nil`; MatchFormer `ScoreLimit = nil`
line 275):

| Mode | Clock | Win | Overtime | Respawn |
|---|---|---|---|---|
| TeamDeathmatch (lines 65-67, 178-192) | 5:00 | first team to **30 splats** | sudden death on a tie at time | 5 s |
| CaptureTheFlag (lines 79-81, 199-213) | 5:00 | first to **3 captures** | sudden death | 5 s |
| FreeForAll (lines 77-81, 179-186) | 5:00 | first to **15 splats** | none | 3 s; 3 s spawn shield ends on attack; TestingMap only |
| Duel | 5:00 duel, 60 s rounds | first to **3 round wins** | next round win decides | off in a round, 2 s between rounds |
| TurfWar (lines 174-188) | 3:00 (MatchConfig 180; Dev Turf War playlist 60 s) | most turf at judging; scores hidden | none | PlayerConfig default |
| GunGame (lines 270-284) | GunGameConfig | the weapon ladder (FFA) | none | GunGameConfig |

Lobby rotation (RotationConfig lines 95-105, LobbyAndMatch deployment): TDM 10:00 / 100 and CTF 10:00 / 10 (both
OvertimeMax 60), FFA 5:00 / 15.

---

## 4. Kill feed (bottom-left player feed)
- Module: `MatchHud.Screens.GameplayScreen.StripFeed` (header lines 1-46, constants lines 60-185), built inside
  `Screen.KillFeed` (template frame 380 x 104, `FeedStyle = "Strip"`). Every strip feed is this bottom-left one since
  cleanup stage 6.
- **5 rows** (`Rows`; pool 7 so two can still be leaving), each for **8 s** (`Life`).
- Place (design px, x0.92 about (41, 961)): left edge x 41; the **newest row at the bottom**, top 933.2 / bottom 961.5
  (12 px above the HP bar's top 973.5), 28.3 tall; older rows step up 32.84 px each on a critically damped spring
  (`StepRate` 16/s).
- Row: a slanted dark strip ("Attacker » Victim", no gun picture) or an event row ("OKKO TIDAL SLAM READY", "FROND TOOK
  YOUR FLAG", in `#C8CAD0`). Looks: Normal `#08080B` at 88 % with names in their team ink lightened 25 % (yours `#FFDE36`,
  "The sea" grey) and a cyan » `#38D9FF`; your splat = a gold strip `#FFE36B -> #FFB31A` (dark names); you splatted = a
  red strip `#FF5D67 -> #D41F35` (white names); both pop x1.08 about their left edge.
- **Font: FredokaOne**, names 19.3 px (`BottomLeft.NameSize` = 21 x 0.92), event words a size smaller (18.3 px), 1.4 px
  black outline.
- **Enter** (s after arrival): the strip wipes in from its left edge (a clip, 0.2 s); the attacker slides in from 22.1 px
  left (+0.06 s, 0.2 s, fade 0.12 s); the » pops 0 -> 1.3 -> 1, no turn (+0.12 s, 0.26 s; StripFeed line 1375); the victim stamps
  1.35 -> 1 (+0.18 s, 0.14 s); event words slide in (+0.12 s) and shimmer once (0.6 s); one shine crosses the row
  (+0.12 s, 0.55 s, alpha 0.45). The older rows step up.
- **Leave** (8 s after arrival, or pushed out: a pushed row rises one more slot): slides 40.5 px left and fades over
  0.3 s. Reduced motion: rows appear and leave at once. Hidden while the big map is open.
- `FeedAnchor = "BottomLeft"`: still on the template, **no code reads it** since stage 6 (`Tests.Hud.FinalHud` still
  checks it). `TouchPosition` (UDim2 attribute on `Screen.KillFeed`, read by GameplayScreen's device layouts): on touch
  the feed moves top right under the kill counter; moved 45 px down on 2026-11-10 with the counter (old value kept in
  `TouchPositionV3`; `reference/gameplay_showcase/build/CHANGES.md`). Code default: `StripFeed.LeftFrame.TouchPosition`.
- Not the XP feed: the bottom-middle "[+5 Coins] Kill" lines are `Final.XPFeed` (section 8).

---

## 5. Timer and Points

### The Final clock (`GameplayHUDNew.Final` stepClock, lines 561-686; pure helpers lines 70-93)
- Text "mm:ss" (two-digit minutes, rounded up; `Final.mmss`), the mode under it ("TDM", "CTF", "FFA", "DUEL"... +
  target icon). Source: `GameplayScreen.remaining` (MatchEndsAt / PhaseEndsAt; rotation RoundEndsAt on lobby rounds).
- C1 entrance: the panel drops 150 px (outBack 0.45 s); C3 the mode stamps 1.6 -> 1 (0.18 s) at +0.25 s, the icon spins
  once (0.5 s).
- **C2 the roll on each tick:** only the digits that changed roll (the whole text when more than the last digit
  changed): the old one rises 22 px and fades by (1 - roll)^2, the new one comes up from 22 px below, 0.2 s outCubic.
- Colour: white; **yellow `#FFE240` from 1:00**; **red `#FF4B4B` from 0:10**; white in overtime.
- **C4 last 10 s:** the clock text kicks x1.22 (0.28 s) at 60, 30 and every second 10...1 (never in overtime); the panel's
  edge glow pulses red each second (alpha 0.85 x u^2, u = part of the second elapsed); the mode icon wobbles +-14 deg
  (0.4 s period). Separately, `HudCallouts` draws the **Countdown ring** (template `Screen.Countdown`, 140 x 140 at
  (960, 356.5), the announcement spot; HudCallouts lines 156-172): ring tinted `#FF4B4B`, each second the number stamps
  from x1.6 and the box pulses x1.08, the number pale red `#FFD0D0` from 3, at 0 the box grows x1.5 while fading (0.5 s)
  and a white ink ring bursts with 10 droplets; it waits while an announcement row or call-out is up.
- **C5 overtime:** "+m:ss" counting up from `OvertimeStartedAt` (`Final.overtimeText`), the mode label flips (0.22 s) to
  "OVERTIME" in yellow and its icon hides; the band shows "OVERTIME!".
- 60 s / 30 s call-outs ("1 MINUTE LEFT!", "30 SECONDS LEFT!") are Notice rows on the band.

### The Points splats (`Final` stepPoints, lines 689-800; `Final.Goo` helpers)
- Template `PointsL` / `PointsR` (Splat, Gloss, Label "Points", Score, ScoreOld, Drop1-4 + Gloss). **Your team on the
  left in your ink**; shown only with two teams (none in FFA). In Duels the number = round wins.
- **S1 entrance:** slides out 120 px from under the clock (outCubic 0.35 s) while splatting on (`Goo.Presets.Splat`
  x0.2 -> x1.12 -> x1, turn 24 deg, at 1/2.4 speed); "Points" stamps 1.5 -> 1 (0.18 s) at +0.3 s; the number counts up
  over 0.5 s from +0.4 s.
- **S2 on a score:** the number rolls (old up 30 px / new from 30 px below, 0.18 s) and **punches x1.38** (`Goo.bump`
  0.36 s, from +0.15 s) with a +-4 deg wobble (0.18 s period, dying over 0.55 s); the splat jelly-squashes (`Goo.jelly`:
  amp 0.14, tau 0.22 s, 3.2 Hz; sy = 1 - 0.85 e) and flashes toward white for 0.18 s. When the score went UP and `GooFx`
  is not false: **4 ink drops** (size 13-20, radius 70, gravity 380, hold 0.3) + **8 lighter droplets** (ink 45 % to
  white, size 5-9, gravity 700, hold 0.25) spray, and **3 drips** slide off the bottom (x 0.36 / 0.56 / 0.74 of the
  width, delays 0.12 / 0.19 / 0.26 s, lengths 9 / 13 / 17).
- S3 / S4: the leader swells +6 % and breathes +-2 % (2.4 s period); a tie puts both back (no "Leading!" badge).

---

## 6. Abilities row
- Template `Screen.Abilities` with `AbilityX`, `AbilityG`, `AbilityZ` (FinalHud KEPT). Each: Base, `Clip.Liquid`
  (CanvasGroup: Cooldown + Wave.Bump1-7), `Clip.Bubble1-3`, Icon, `Names.<Tier>` (Bar / Text), `Count`, `Key` (top right)
  (`reference/final_gameplay_hud/code_map/MAP.md` section 7). Bottom centre (about x 718-1174, y 884-1021 design px
  from the 10-21 build scripts; the 11-10 capture agrees); on touch at (0.5, 0.79).
- Binder `GameplayHUDNew` stepAbilities (lines 1250-1398):
  - **X = the Special** (Tidal Slam or Ink Tempest), key X (pad Y). Countdown from `SpecialLockedUntil`; total = the
    special's own Cooldown (BalanceConfig **Tidal Slam 20 s, Ink Tempest 16 s**) else `SpecialConfig.Lock.UseSeconds`
    10 s; a spawn lock of 5 s (`Lock.Seconds`) shows as a part-full liquid. The special's charge gauge is not drawn
    (specials are pure cooldowns in matches).
  - **G = the grenade** (key G, pad B): `GrenadeLockedUntil`, total `SubWeaponConfig.GrenadeCooldown` 10 s; with the
    Ink RPG in the utility slot: its `Cooldown` 8 s.
  - **Z = Ability 2 "Rain Cloud"**, always "SOON" (dim, key Z, unbound).
  - **Cooldown look:** the dark liquid floods to its level in 0.18 s (outCubic) after a use, then drains with the time
    left (level = remaining / total); a wavy surface (1.3 px idle, +4.5 at the use decaying e^-3t, +2.2 each second
    decaying e^-4t); bubbles while the level > 12 %. `Count` = whole seconds left (shown only while cooling), stamping in
    x1.35 each second; the icon hides while cooling and stamps back x1.3 when ready; the slot dips 0.93 -> 1.06 -> 1 on a
    use; a refused press shakes +-7 px for 0.32 s and turns the count red `#FF5A5A`; key text at 45 % and the tier name
    at 35 % while cooling. The "ready" banner (Announce lane B) is OFF (`AbilityBanner` false).
- **The board's three dark "Assassin's Talon" cards (7 / 10 / 4, keys 1 / 2 / 3) vs live:** the shape matches (three dark
  square slots with a countdown number while cooling and a key cap), but the live keys are **X / G / Z** (1 / 2 / 3 are
  the weapon slots) and the three slots hold three different things (Special, Grenade / RPG, Rain Cloud SOON). Live
  numbers = whole seconds left on that slot's cooldown.

---

## 7. Hit feedback (both live)
- **Damage numbers** - `CombatTextScreen` (its own ScreenGui) "Pop" look, the default since 2026-11-06 (`DamageNumbers`
  attribute `Look` "Pop" or unset; "Ink" / "Classic" = rollbacks; lookOf lines 917-945; `CombatTextScreen.Pop` lines
  349-390): FredokaOne, white `#E5E5E5` body / gold `#FDC02A` headshot / red `#FF3B3B` the eliminating hit; world-sized
  (1.5 studs, 30-74 px at 1080p) right above the enemy's shoulder; pop x1.2 (first) / x1.15 (later) / x1.2 (kill),
  0.09 s + 0.07 s settle; stays 2.4 s after the latest hit, fades 0.3 s rising 1 stud; stacked (max 3, StepUp 1.15,
  StepRight 0.55, tilt -8 deg, merge window 0.06 s). Live-checked 11-06 / 11-07 (memory damage-numbers-pop).
- **NewCrossHair reactions** - `CrosshairRig` (template `Crosshair` `CrosshairStyle = "New"`; `CrosshairConfig`
  `HitTint` lines 134-138, `New` lines 268-305): shot = dot x1.25 (0.08 s), ring x1.03 (0.1 s); hit = the lines pinch
  14 % (in 0.05 / out 0.11 s), the ring flashes full, the rig tints **white** (hold 0.1, fade 0.15 s); headshot = dot
  x1.7 (0.22 s) and **gold `#FFD23F`** (hold 0.25, fade 0.2); splat = the lines close into a diamond at +-52 (in 0.09,
  hold 0.22, back 0.33 s, overshoot 1.8), ring x1.3 and dot x1.4 (0.3 s), a team-ink ring bursts r 68 -> 118 (0.42 s), 8
  droplets fly off, **red `#FF3B3B`** (hold 0.45, fade 0.25); hostile under the aim: ring at 75 %, red. Seen live in the
  10-27 polish playtest and every cleanup-stage playtest (STRIP.md).
- Also live: the enemy's red outline flash on a hit (CharacterVisualController TeamOutline), hit sparks + InkHitBody sound
  (FXController, CombatFeedback), a kill's FOV punch 1.4 + edge flash (FXConfig `KillFlash`), kill coins (CoinDrop).

---

## 8. Live FinalV4 parts (so the plan can say what stays)
Under `Screen` unless noted; binder in brackets.
- **Top:** round minimap top left with the "M MAP" pill (`Minimap`, MapStyle "Round"; Trythis + MapController); clock +
  mode (`Timer`; Final); Points splats either side (`PointsL` / `PointsR`; Final); **top-10 roster** of player cards
  under them (`Top10`; Final.Roster: real top 10 by kills, phones top 6, x1.15, no "you" highlight); **server status
  row** top right "region, pin, ping, FPS, Version 0 (BETA)" (`ServerStatus`; phones ping + FPS x1.5); **kill counter**
  "kills / N Streak" under it (`TagCounter`; Final, gold flash every 5th).
- **Middle:** NewCrossHair + ink arc (`Crosshair`; CrosshairRig), RELOAD / NO INK (InkWarning), damage arrows
  (`IncomingShot.Indicator` look; DamageArcs), the **announcement band** stack under the top 10 (`Announce.LaneA`,
  `Look = "Splat"`: streak lines, "<NAME> TOOK 1ST!", CTF flag lines, your feats, every time / notice call-out), the
  last-10-s Countdown ring, quest call-out (`Callout`; the quest banner screen usually takes it).
- **Bottom:** HP bar (`Player`), kill feed (`KillFeed`), **XP feed** (`CoinFeed` Style "XP" + `XPFeed`; Final.XPFeed:
  "[+5 Coins] Kill / Headshot / Dominating / Assist", 4 lines x1.25, goo streak on Kill lines, centred above the ability
  row), **currency pill** + flying coins (`Currency`, `FlyingCoins`; Final.Coins: off the right edge at rest, coins fly
  to it), ability row (`Abilities`), gun cards + weapon name (`GunSlots`), key pills (`KeyBar`).
- **Overlays** (sibling of Screen): `TopScrim` / `BottomScrim` (soft dark fades at the top 0-300 px and bottom 860-1080 px),
  `LowHealthEdge`. Screen-edge goo: `EnemyInkBorder` (+ HitInk).
- **Hidden parts kept as look sources:** `KillBanner` (Announce reads its look), `SpecialPrompt`, `Version` (replaced by
  ServerStatus), `ModeLabel`, `ToastSlot`, `Actions` (its Reload key cap feeds RELOAD), `EnemyHealthbar` (the look of the
  over-head enemy bars, `Screens/EnemyBars`), `CoinFeed` (the coins' origin), `KeyBar.LobbyBtn`.
- **Other screens during a match** (own ScreenGuis): CombatTextScreen (damage numbers), SplattedScreen (death screen),
  LeaderboardScreen (TAB), StageMapScreen (M), QuestCompletedScreen (quest banner), the match-end screens, map voting,
  EquipScreen (respawn loadout), MatchTripController's ROUND / GO! stamp.

---

## Summary

| Board part | Live today | Status | Notes |
|---|---|---|---|
| Slanted HP bar with a number ("180") | `Screen.Player` straight pill, "Cur/Max" ("185/200"), colour ramp, hit shake, low pulse <= 30 % (GameplayHUDNew stepPlayer) | 🆕 | Data all live (`HP` / `MaxHP` attributes, 200 max): slant art + single number = template + small binder change |
| Missing health as a red chunk | `Player.Trail`: pale `#F4FFD0` at 50 %, holds 0.35 s, drains 1.3 bars/s; black empty track | 🆕 | Recolour / keep the chunk: binder + template |
| Overheal strip over 200 | None: HP clamps to MaxHP 200 everywhere (DamageModel Heal / regen); no shield or overheal source | 🔧 | Needs server rules (HP above max or a shield attribute + where it comes from) before any HUD |
| Big ammo count "4 \| ∞" | Hidden: "28 \| 90" text exists but `AmmoCount = false`; reserve = floor(ink / InkPerRound), not infinite | 🆕 | `Ammo` / `MagSize` replicated; decide "∞" vs ink rounds |
| Weapon name "ASSAULT RIFLE" | `GunSlots.WeaponName` = the item's name ("Ink AK") in tier gradient | 🆕 | Class names exist in the lobby's `WeaponsModel.Classes` only |
| Three square slot cards keyed 1/2/3 | Card row live (115 / 144 px, badges 1/2/3, W1-W9 + Showcase effects) | ✅ | Restyle only; motions can stay |
| Ammo badge on each card | Badge = slot key only; only the active slot's ammo is replicated | 🆕 | Client predictor has every slot's rounds (`Arsenal.GetAmmo(a, i)`): needs a getter + badge text |
| "F Quick Utility" pill | F = Quick Melee (no hint); the utility is G ("G Grenade" pill + G ability slot) | 🆕 / 🔧 | Relabel / rebind G = small (F collides with melee: user's pick); a new utility = new system |
| "ROUND / WON" announcement | Duels only: "ROUND n" -> "GO!" trip stamp, "ROUND 1" / "ROUND OVER!" / "ROUND DRAW!" band rows; no won / lost, no match point | 🆕 (Duels) / 🔧 (other modes) | Duels: derive WON / LOST from `RoundOver.WinnerTeamId`, match point from TeamScores vs ScoreLimit - 1. TDM / CTF / FFA have no rounds |
| Kill feed bottom left | StripFeed: 5 rows x 8 s, newest at the bottom, FredokaOne | ✅ | Restyle only |
| Timer + Points | Final clock (roll, last 10 s, overtime) + Points splats (S1-S4) | ✅ | |
| Ability row | X / G / Z with liquid cooldown + count | ✅ | Board's keys 1/2/3 and three identical cards differ from live |
| Damage numbers + crosshair hits | CombatTextScreen "Pop" + NewCrossHair white / gold / red | ✅ | |
| Hurt / red tint | HitInk goo, damage arrows, LowHealthEdge <= 30 %, contrast pulse + shake | ✅ | A full-screen red tint like the reference would be 🆕 |
| Round tally (pips) / between-round countdown (reference frames) | Points splat number = round wins in Duels; no round clock or intermission count | 🆕 (Duels) | Server already sends RoundStart `Duration` 60 and the intermission is server-side (4-12 s) |
