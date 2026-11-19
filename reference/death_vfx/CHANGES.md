# Death goo burst (WIP place, 2026-10-09)

The user's request: "Now create me a plan for an enemy & players death effect. Use the current VFX for the impact,
trail, and meshes to design this. When a user, teammate, or enemy gets killed then this explosion effect will play
with ink gooey effect coming out of the player."

The plan is in `PLAN.md`. The user answered "go with your picks":
- **D1:** two tones;
- **D2:** swell and pop;
- **D3:** about 10 studs of reach;
- **D4:** drop the ground ring;
- **D5:** the full burst, camera-safe, on your own death.

## Status

**Pushed 2026-10-09** (the user: "push it") after the staged preview checkpoint. Checksum-guarded: every target
matched its pulled checksum; all 11 files compiled and FreshRequire loaded every module.

Checksums (old → new):
- ShotVfxConfig 3555295079 → **1453689318**
- ShotVfx 3260626608 → **3185890803**
- ProjectileRenderer 2351698750 → **383114954**
- FXConfig 3484941863 → **3768022935**
- FXController 1080164577 → **1240560034**
- PuppetAnimator 1598917598 → **414257168**
- CharacterVisualConfig 879963217 → **1041914158**
- ShotVfx.spec 988836246 → **2110361073**
- Quality.spec 3091649332 → **2866796503**
- PuppetAnimator.spec 2885736748 → **859619119**
- Puppet.spec 3812405059 → **2535208797**

Specs after the push: ShotVfx 45/0, Quality 13/0, Puppet 50/0 (PuppetAnimator + Puppet), AudioFX 163/0/1.

## Staged Edit preview (2026-10-09, nothing live)

`code/death_preview.lua` (also the skill's `scripts/studio/death_preview.lua`) ran the NEW sources from temporary copies
in Studio. All 11 pulled sources matched the local before checksums; every new file compiled.
- **Before / after / video:** `screens/compare_video_today_new.jpg` (+0.10 / +0.25 / +0.50 / +0.75 s after the pop).
  - Today's burst is gone by +0.75 s.
  - The new strings of two-tone beads hang until ~+0.8 s, like the video.
- **Victim view:** `screens/victim_view_p030.jpg`.
- **Tuned on the way:**
  - Jitter 5 → 2.5°: the strings had looked scattered at +0.5 s.
  - HeadLife 0.75–0.95 → 0.85–1 s, BeadLife 0.5–0.85 → 0.65–0.9 s, Shrink 0.4 → 0.35: they had shrunk away before the video's
    +0.75 s.
  - DripEvery 0.12 → 0.3 s: ~70 live drips per death.
  - High Goo.MaxLive 220 → 260: three full bursts in one frame (84 each) had evicted the first burst's heads.
  - makeGooRoom: ties go to the smallest bead.
- **Preview lessons:**
  - The first burst of a fresh ShotVfx creates ~290 parts, which stalled Edit mode once: warm up one cycle first.
  - While frozen, the effect clock stops, so the next cycle's bursts counted the frozen ones as showing (MaxBursts) and
    came out thin: the preview now Clears on release.
  - FXController's Mist puffs aren't drawn in the preview, so the video's blue haze is missing from the "new" row; it
    plays in game.

## Changes (as built locally)

| Script | Change |
|---|---|
| `Shared.Config.ShotVfxConfig` | `GooBursts.Death` preset, `Trails.Goo`, `TierSpec.Goo` + each tier's Goo counts (strings / beads / trails / drips / own budget / max full bursts) |
| `Client.Rendering.ProjectileRenderer.ShotVfx` | `GooBurst(position, axis?, color, altColor?, preset, scale?, cameraSafe?)` with helpers `gooDirection` / `awayFrom`. Goo bits: their own budget, `Drag`, a stretch that eases to round, hidden near the lens on your own death. Heads move pooled trail carriers and shed JumpGoo drips. `Serial` on bits. Stats Goo / GooSpawned / GooBursts / GooThinned. Bit pool 200 → 360. Export type: `Globs(…, land?)` (missing since squid mode) + GooBurst. |
| `Client.Rendering.ProjectileRenderer` | `PlayInkGoo(...)` (additive) |
| `Shared.Config.FXConfig` | InkLine Kind `"Goo"` + `Preset`. DeathBurst = Body 1.8 + Goo Death + JumpRipple 1.8 (on the found surface, offset 0.08) + Mist ×5. The 9 Globs and the glob Ring are removed. |
| `Client.Controllers.FXController` | PlayOptions `GroundAt` / `Airborne` / `AltColor` / `CameraSafe`. Ground lines use GroundAt. playInk `Goo`. `squidSurface` moved up before the deaths section (playDeathBurst uses it). `playDeathBurst(…, altColor)`: floor / wall / air, the victim's ink when there's a killer, camera-safe for your own death. onBurst skips a Burst for a death the event fallback already played. |
| `Shared.Characters.PuppetAnimator` | The swell: on Dead the form stays shown `Death.SwellTime`, puffing up `Death.Swell` (through the spawn-pop scale), then hides and fires "Died". It fires at once without a root; a state change during the swell fires it at once. |
| `Shared.Config.CharacterVisualConfig` | `Death = { SwellTime = 0.1, Swell = 0.18 }` |
| Specs | **ShotVfx.spec +6** (goo bursts). **Quality.spec +1** (DeathBurst) + Goo kind / preset check. **PuppetAnimator.spec:** "hides instantly" becomes "swells, then hides" + rootless / respawn-during-swell. **Puppet.spec:** "shows nothing while dead" waits for the swell. |

Re-apply: `python3 -I code/apply_death.py <pulled> <out> [only these files]` (parts in `code/parts/`). Pulled names:
ShotVfxConfig, ShotVfx, ProjectileRenderer, FXConfig, FXController, PuppetAnimator, CharacterVisualConfig,
ShotVfxSpec, QualitySpec, PuppetAnimatorSpec, PuppetSpec (.lua).

Local before checksums (the patch base):
- ShotVfxConfig 3555295079, ShotVfx 3260626608, ProjectileRenderer 2351698750
- FXConfig 3484941863, FXController 1080164577
- PuppetAnimator 1598917598, CharacterVisualConfig 879963217
- ShotVfx.spec 988836246, Quality.spec 3091649332, PuppetAnimator.spec 2885736748, Puppet.spec (mirror 2026-10-07)

## Verification after the push (2026-10-09)

- **Full suite:** 3957 passed, 3 failed, 90 skipped (200 s, run_suite_bg with the result read from the Studio log; the
  call collecting it timed out while the suite held Studio). None of the failures is ours:
  - Maps/TidewaterPlaza "TestingMap validates without errors": 23 map errors, also failing in the UI session's run
    before our push;
  - Lobby/LobbySpawnShine and Lobby/LobbyDrips: UI tween-timing specs that fail with Studio in the background.

  Our new specs all pass (ShotVfx 45/0, Quality 13/0, Puppet 50/0).
- **Live** (TeamDeathmatch on TestingMap, 19 bots, renderer tier High). Studio was in the background: RenderStepped
  0/s and Heartbeat ~13/s, so nothing was drawn and there are no play screenshots or frame times. The client still
  stepped the effects. Results:
  - A DeathBurst played 16 studs in front of the camera (FXController DevBridge Play): goo bursts +1, 84 bits
    (12 × 7), impact globs +0, so the old globs and ring are gone.
  - My own death in the sea: DeathBurst +1, goo bursts +1, 84 bits.
  - A second sea death, sampling every InkBit within 16 studs of the burst for 0.8 s (12 samples, 1068 bit-frames):
    the closest bit to the death camera was 14.5 studs (the camera 19.6 studs away), and the widest angle toward it was
    exactly 35° off, so camera-safe works.
  - A real bot kill 143 studs away (the thin range): bits in both inks, #ff8a14 ×29 and #2f5bff ×25, though shot globs
    near the fight may be among them. Two-tone works on a real kill.
  - Deaths at 159–175 studs drew no goo (Lod.Thin 150), as designed.
  - No errors from FX / ShotVfx / the puppets in the Output; Fallbacks 0.
- **Not verified live:**
  - frame time in a 10v10 fight, and what the burst looks like on screen in play (the preview frames show the look);
  - a wall swimmer's death and a death in mid-air (spec + preview only);
  - the swell-and-pop in play (spec + Puppet spec only);
  - the Low / Medium tiers.

## Review fixes (2026-10-09, pushed)

A parallel code-review agent read the patch. Fixed and pushed:
1. **FXController:** deaths look for their floor `DEATH_FLOOR_REACH` = 6 studs below the burst (squidSurface gained
   `floorReach`). The squid splashes' 3.5 reached only ~0.06 studs past a kid's chest + swell, so a taller avatar's death
   counted as in the air, or as on a wall within 4 studs.
2. **PuppetAnimator:** no swell for a submerged squid. Posed in the Dead state it would surface, leave its wall and
   show its eyes for the swell. It pops at once, as before.
3. **ShotVfx:** only full bursts count toward MaxBursts. Far, thin ones had been able to thin a near burst.
4. **FXController:** the event fallback (no puppet Burst) bursts `DEATH_CHEST_LIFT` = 3 above the event's position,
   which is the feet.
5. **ShotVfx:**
   - spawnGoo meets a lowered budget at once (a loop);
   - wall bursts also end on the floor below them;
   - ShotVfx.spec: the lens check runs on Medium (no goo drips: ~0.3 % of random seeds could fail on a drip);
   - the far thin burst now stays showing while three full ones play.
6. **PuppetAnimator.spec** +1: a submerged squid pops at once.

Left as they are:
- the floor end is one height under the burst (ledges and slopes);
- on avatars the swell shows as the spawn pop's stretch pose, not a uniform puff (avatars are posed, not scaled).

Checksums (first push → now):
- ShotVfx 3185890803 → **465342333**
- FXController 1240560034 → **2487433968**
- PuppetAnimator 414257168 → **3037975920**
- ShotVfx.spec 2110361073 → **810708098**
- PuppetAnimator.spec 859619119 → **2391569370**

The others are unchanged from the first push. Specs: ShotVfx 45/0, Quality 13/0, Puppet 51/0, AudioFX 163/0/1, Squid
71/0/3.
