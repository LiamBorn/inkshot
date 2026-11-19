# Muzzle splash on the barrel: before / after check (2026-10-11)

## The request
> move the muzzle splash to the gun barrel in first person & 3rd person
> check it in both views once it's pushed

The change was built and pushed by the "Gun muzzle VFX shot effect" session (`ShotVfxConfig.MuzzleShot`, rig parts
named `InkMuzzleRig`, stats `Renderer.Vfx.MuzzleShots` / `Muzzles` / `MuzzleRigs`). This folder holds the
settings session's independent check of it.

## Before (old splash at the gameplay muzzle, own Ink AK)
| | First person | Third person |
|---|---|---|
| Barrel tip on screen | (1022, 642), 3.82 studs from the camera | (1043, 817), 22.8 studs from the camera |
| Grip.Muzzle attachment off the real tip | 0.37 studs (~50 px) | 0.37 studs |
| Splash (gameplay origin) off the tip | 2.09 studs, 2.10 from the camera: globs at the right screen edge | 1.69 studs |

Screens: `before_first_person.jpg`, `before_third_person.jpg`.

## After (peer's push)
Method: a RenderStepped sample over 3 s per view. For every visible `InkMuzzleRig`, it took the distance to the
nearest puppet gun tip, `Grip.CFrame:PointToWorldSpace(MuzzleShot.Tips[gun])`.

| Window | Rig to tip (bots' guns) | MuzzleShots (on a barrel) | Fallback splashes |
|---|---|---|---|
| 1 (3 s) | n = 72, median **0.000**, max 10.3 | +36 | +9 |
| 2 (3 s) | n = 37, median **0.000**, max 5.2 | +18 | +7 |

- Bots' shots start on their barrel tips. The few large values are probably rigs still held (Hold 0.25 s) after a
  bot moved, or a rig matched to a neighbour's gun.
- Fallback splashes still play for about 1 in 5 shots, probably bots with no puppet gun near them (far away or
  culled). Not investigated.

### First attempt: not verified (see the third attempt below)
- **The local player's own shots, in either view.** The held-LMB input was blocked as interfering with the user's
  work: the user had said they would test it themselves.
- Partway through, the settings menu was open and CameraView read **Third**. That change was not made by this check:
  a DevBridge "Set" call was shown to do nothing. The user was most likely in the playtest. The check stopped there,
  and the profile setting was left as the user set it.
- No "after" screenshot: the capture came back as a solid orange frame.

### Second attempt (after "Studio is free now, go ahead")
- Playtest started and deployed in first person: FOV 88.5, the camera 1.96 studs from the root, gun InkAK.
- Profile setting: CameraView set to **First** through `PlayerGui.InkMenu.DevBridge` `SetSetting`. It was Third
  before.
- No input landed: VirtualInput refused both mouseButtonDown and mouseButtonUp ("duplicate button state").
  - Yet Shots rose 158 → 188, so someone else was firing in the game view.
- About a minute in, the playtest was stopped from outside, and the sampler state went with it.
  - Its "first frame" count is rig activations, not shots: continuous fire keeps one rig alive (Hold 0.25 s).
  - So "1 own rig vs 91 bot rigs" says nothing about missing rigs.
- Still owed: own-shot rig to tip distance in both views, a burst-rifle burst (rounds 2–3 should each get a rig),
  and a screenshot of the flash on the view gun.

### Third attempt: done (own shots, both views)
Setup: rotation TDM, Ink AK, LMB held. The PreRender sampler compared the rig's position against Grip × Tips in
studs, and its screen position against the tip's in pixels.

| View | Rig to tip | On screen | My shots | ΔMuzzleShots / ΔFallback in the window |
|---|---|---|---|---|
| 1st person (FOV 88.5, eye 1.96 from the root) | **0.000** studs, 0.00 px (198 frames) | 198 / 198 | 153 | 303 / 37 |
| 3rd person (boom 11–12) | **0.000** studs, 0.00 px (159 frames) | 159 / 159 | 102 in 23.3 s | 201 / 23 |

- **Bots-only baseline:** a 5 s idle window gave 4.4 MuzzleShots/s and 1.6 fallbacks/s.
- **3rd-person window:** bots alone would give about 103 MuzzleShots and 37 fallbacks. Measured: 201 = 103 + my 102,
  with 23 fallbacks. So every own shot got a barrel rig, and none fell back to the old splash. No Super Jumps in the
  windows.
- **Bot fallbacks:** bots still fall back on about 27 % of their shots. Every bot rig that did spawn sits at 0.000.
  The fallbacks are likely shots with no barrel or a gap over MaxGap (6), e.g. squid form or culled puppets. Not
  investigated; passed to the muzzle-VFX session.
- **Screens:**
  - `after_first_person_reload_flash.jpg` / `after_first_person_flash_zoom.jpg`: the orange flash and spikes sit on
    the view gun's tip.
  - `after_first_person_firing.jpg`
  - `after_third_person_firing.jpg`: the camera sat low behind a ramp, so the flash is hard to see. The numbers
    cover this view.
- **Not done:** a burst-rifle burst. It isn't in the loadout, and a QA Equip aborts the rotation round.
- **Afterwards:** the profile CameraView was restored to **Third** (as the user had it), the sampler disconnected,
  and the playtest stopped by me.
