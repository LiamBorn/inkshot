# settings-audio: Weapons and Movement volume buses (2026-10-15)

Part of the InkShot Settings build (`../../PLAN.md`, `../CONTRACT.md`). This session owns the two new settings
`WeaponsVolume` and `MovementVolume` (number 0–1, default 1; the coordinator added them to `SettingsConfig`).
Everything is live in Studio "WIP" (Edit mode, pushed with `multi_edit` hunks). Nothing is playtested yet.

## What changed

| Script | Before | After | Change |
|---|---|---|---|
| `ReplicatedStorage.Shared.Config.AudioConfig` | 1238215747 | 3426547459 | `BusName` adds `"Weapons" \| "Movement"`. The 26 weapon cues go on `Weapons` and the 11 movement cues on `Movement` (lists below). `BusGains` adds `Weapons = 1, Movement = 1` (the SFX gain). New `SplitBuses = { Weapons = "SFX", Movement = "SFX" }` names the fallback bus for the rollback. 44 hunks, comments only besides these. |
| `…Client.Controllers.AudioController.AudioMath` | 1874290752 | 2399074048 | `VolumeSettings` adds `WeaponsVolume? / MovementVolume?` (nil = 1). `BusGains` adds `Weapons? / Movement?` (nil = the SFX gain). `BusVolumes` adds `Weapons, Movement`. `busVolumes` computes the two buses. New pure `AudioMath.busFor(bus, split, fallbacks)`. |
| `…Client.Controllers.AudioController` (hot shared file) | 4268237880 | 4280188676 | `SETTING_KEYS` and the default `volumes` add the two keys, so `readVolumes` and `Changed` pick them up. `buildInstances` builds `Weapons` and `Movement` under `Master`, and SFX, Weapons and Movement each get their own identical "Glue" compressor. New `busOf(spec)` gives every voice its bus through the switch. New `rerouteVoices` moves pooled voices when the switch flips. DevBridge has a new `"Routes"` command. 10 hunks. |
| `ServerStorage.Tests.AudioFX.CueMapping.spec` | 2922059370 | 2778979003 | The catalogue check now also accepts the `Weapons` / `Movement` buses (one line). |
| `ServerStorage.Tests.AudioFX.AudioBuses.spec` | (new) | 4071070137 | 19 tests (below). |

Checksums are `(h*31+byte) mod 2^32` of the whole source. `before/` and `after/` hold exact copies. `tools/hunks.py`
rebuilds every hunk from `before/` and checks each against `expected/`: all 3 pushed scripts matched byte for byte.
`hunks/*.json` are the hunk lists as pushed.

Attribute set: `StarterPlayer.StarterPlayerScripts.Client.Controllers.AudioController` has `SplitBuses = true`
(boolean). A missing attribute also counts as on.

### Bus tree (SoundService.InkAudio, built on the client at Init)

```
Master            MasterVolume
├─ SFX   + Glue   SfxVolume ("Effects"): paint, bombs, specials, hurt
├─ UI             UiVolume
├─ Music          MusicVolume (duck, loading-screen hold)
├─ Weapons + Glue SfxVolume × WeaponsVolume
└─ Movement + Glue SfxVolume × MovementVolume
```

### Cue → bus

- **Weapons (26):** ShootShooter, ShootDualies, ShootSplatling, ShootBlaster, BlasterPump, BlasterBoom, ShootShotgun,
  ShootBurst, ShootRocket, RocketBoom, ShootPistol, ShootCharger, ChargerCharge, ChargerFull, RollerFlick,
  RollLoop, DodgeRoll, SloshThrow, SloshLand, SplatlingSpin, SplatlingReady, SplatlingWind, EmptyClick,
  WeaponSwitch, ReloadStart, ReloadEnd. This is the whole "weapons" block of `AudioConfig.Cues`, so it covers
  every player's guns, enemies' included (remote shots play the same cues).
- **Movement (11):** SquidIn, SquidOut, SwimSplash, SwimLoop, ClimbLoop, Jump, Land, StepDry, StepInk, StepEnemy,
  EnemyInkSizzle.
- **Stays on SFX:** paint (SplatSmall/Big, InkHitWall/Body, InkDrip), bombs (BombThrow/Beep/Explode), specials
  (SpecialActivate/Slam, StormRain/Thunder, SuperJump, SuperJumpLand), and Hurt. UI and Music cues are unchanged.
- **Judgement calls** (each is one line in AudioConfig if you want it moved):
  - **BlasterBoom / RocketBoom / SloshLand go to Weapons.** They are the gun's own shot exploding or landing.
  - **DodgeRoll goes to Weapons.** It is the Dualies' roll, an action of the weapon, and sits in the weapon block.
  - **SuperJump / SuperJumpLand stay on SFX.** They are special abilities, not walking or swimming.

## The volume maths (why defaults sound the same)

Today an effect sound's bus level is `taper(SfxVolume) × BusGains.SFX`, with `taper(v) = v^1.5`.
The two new buses are:

```
Weapons  = taper(SfxVolume) × taper(WeaponsVolume)  × BusGains.Weapons  (= BusGains.SFX = 1)
Movement = taper(SfxVolume) × taper(MovementVolume) × BusGains.Movement (= BusGains.SFX = 1)
```

These are siblings of SFX under Master, so Master multiplies them exactly as it does SFX. Flat buses fold Master
in the same way.

- **Defaults sound the same.** With WeaponsVolume = MovementVolume = 1 (the default), `taper(1) = 1` and both
  buses equal the SFX bus exactly. This holds for every SfxVolume and MasterVolume a player has already set, not
  only the default 0.85, so nobody's mix changes. The spec checks this with exact (`toBe`) equality.
- **"Effects" (SfxVolume) stays the master of all effect sounds.** Turning it down lowers paint, bombs, weapons and
  movement together, as it does today, and Effects 0 still mutes them all. Weapons and Movement then trim their
  share under it. The alternative was to make Weapons / Movement independent of Effects, as
  `taper(0.85) × taper(WeaponsVolume)` with a fixed 0.85. That would have made guns and steps suddenly louder or
  quieter for every player who had moved Effects away from 0.85, so it was not used.
- **Compressor.** Each of SFX, Weapons and Movement has its own "Glue" (Threshold −14, Ratio 3, Attack 0.01,
  Release 0.15, GainMakeup 0, the same as SFX's). Below the threshold the mix is identical. In very loud bursts
  (rapid fire + splats + steps at once) three compressors each squeeze their own share instead of one squeezing the
  sum, so peaks can come out marginally hotter. PLAN.md already accepts this.
- The music duck and HoldMusic only touch Music, as before.

## Rollback

- **Switch (live, no code change):** set the attribute `SplitBuses = false` on
  `StarterPlayer.StarterPlayerScripts.Client.Controllers.AudioController`. This affects new joins. To flip it
  mid-playtest, set it on the client copy at `Players.LocalPlayer.PlayerScripts.Client.Controllers.AudioController`.
  Every weapon and movement cue then plays on SFX again, exactly as before 2026-10-15, and pooled voices move at
  once (`rerouteVoices`). WeaponsVolume / MovementVolume then do nothing, and the two empty buses stay in the tree.
  ```lua
  game.StarterPlayer.StarterPlayerScripts.Client.Controllers.AudioController:SetAttribute("SplitBuses", false)
  ```
- **Full code revert:** restore the three scripts from `before/` and `Tests.AudioFX.CueMapping.spec` from
  `before/`, then delete `ServerStorage.Tests.AudioFX["AudioBuses.spec"]`. Check each live checksum equals the
  `after` column first, so nobody else's later edit is overwritten.

## Specs (Edit mode, filtered, 2026-10-15)

`AudioFX/AudioBuses.spec` (new, 19 tests):

- **Cue mapping:** every weapon cue is on Weapons, every movement cue on Movement, the SFX / UI / Music cues stay
  where they were, and Weapons / Movement hold exactly the listed cues. `SplitBuses` maps both buses to SFX.
- **Routing (`busFor`):** with the split on, every bus is its own. With it off, Weapons and Movement fall back to
  SFX and every cue lands on the bus it had before today.
- **`busVolumes`:**
  - At the defaults, Weapons and Movement equal SFX exactly, for every Effects / Master level, nested and flat.
  - Today's four buses are unchanged by the new settings.
  - The formula holds, and each slider moves only its own bus.
  - 0 mutes its bus, Effects 0 mutes all three, and Master 0 mutes them on flat buses.
  - The duck leaves them alone.
  - Older callers that pass neither the new settings nor the new gains get Weapons = Movement = SFX.
  - Values are clamped like the other sliders (2 → 1; −1 and NaN → 0).
- **AudioController:**
  - A source check that the two keys are read and every voice goes through `busOf` (no `buses[spec.Bus]` left),
    and that the switch is wired.
  - A real `Init()` builds `Master > Movement, Music, SFX, UI, Weapons`, with Glues on Weapons and Movement
    identical to SFX's and none on UI / Music. `Stop()` cleans up, and no InkAudio / InkAudioEmitters is left
    behind (checked after the run).

| Filter | Result |
|---|---|
| AudioFX/AudioBuses | 19 passed, 0 failed, 0 skipped |
| AudioFX/AudioMath | 19 / 0 / 0 |
| AudioFX/CueMapping | 25 / 0 / 0 |
| Menus/UiVolume | 3 / 0 / 0 |
| AudioFX/SamplePreload | 3 / 0 / 0 |
| AudioFX/Quality | 13 / 0 / 0 |
| AudioFX/Pool | 6 / 0 / 0 |
| AudioFX/VoiceAllocator | 10 / 0 / 0 |
| AudioFX (whole folder, incl. the above) | 193 / 0 / 1 |
| InputCamera/Settings | 9 / 0 / 0 |
| Data/Settings | 7 / 0 / 0 |

The client `SettingsController.SettingsSchema` accepts both keys (`isKey` true; `sanitizeValue(0.5)` ok), so
`GetValue` and `Changed` reach AudioController with no edit there.

## API

There is no binder API: AudioController reads the settings itself. Studio-only DevBridge on the client copy
(`PlayerScripts.Client.Controllers.AudioController.DevBridge`):
- `Invoke("Buses")`: every bus's SoundGroup.Volume. Now includes Weapons and Movement.
- `Invoke("Routes")` (new): cue → the SoundGroup name its voices use right now. This follows the switch.

Optional idea for the coordinator's panel: play a sample cue when a slider is released, so players hear the level.
For example `AudioController:Play("ShootShooter")` for Weapons, or `"StepInk"` / `"Jump"` for Movement.

## Live checks owed (only a playtest can prove these)

1. **Bus levels at the defaults:** in a match, `DevBridge:Invoke("Buses")` should show Weapons = Movement = SFX
   (≈ 0.7837 at Effects 0.85) and Master ≈ 0.7155 at 0.8.
2. **Routes:** `DevBridge:Invoke("Routes")` should give ShootShooter → Weapons, StepInk → Movement, SplatSmall → SFX
   and HitMarker → UI.
3. **Listening at the defaults:** shots, reloads, steps, jumps and squid / swim should sound as loud as before.
4. **Loud fights:** listen in a busy fight (rapid fire + splats) for anything clipping or hotter than before; this
   is the compressor note above.
5. **Weapons slider to 0:** own and enemy shots, reload, weapon switch and empty click go silent. Paint splats,
   bombs, specials, hit markers and music stay.
6. **Movement slider to 0:** steps, jump, land, squid in / out, swim / climb loops and the enemy-ink sizzle go
   silent. Shots stay.
7. **Effects to 0:** all three buses go silent. Effects back up with Weapons at 0.5 should make guns quieter than
   paint.
8. **Live change:** move the sliders while a swim loop or charger charge is playing; the loop should follow (the
   bus volume updates on `Changed`).
9. **Rollback mid-match:** set `SplitBuses = false` on the client copy. `Routes` should show everything on SFX, and
   the Weapons slider should stop doing anything.
10. **Saving:** WeaponsVolume / MovementVolume survive a rejoin. That is the coordinator's settings save path; it
    was not touched here.
