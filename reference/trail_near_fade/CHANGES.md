# Trail near fade in first person (2026-10-11)

## The request
> fade the shot trail's near end in first person

(The follow-up to `../settings_live` and `../first_person_camera`: in first person the ink trail looked big right by
the gun.)

## Why it looked big
Rounds leave from the GAMEPLAY muzzle: chest (feet + 4.2) + 1 right + 2 forward along the aim (WeaponConfig,
`ShotMath.GetMuzzle`). The first-person eye is at feet + 3.45, so that point is only ~2.4 studs from the camera,
slightly above eye level. A Trail is a camera-facing ribbon whose newest part is full width, so its start filled the
lower right of the screen. The muzzle-VFX session measured the same (the round's first frame ~2 studs from the camera).

## What changed
- `ProjectileRenderer`:
  - `Spawn` flags a round `NearCamera` when it is the shooter's own (`Predicted`), not a rocket, and leaves within
    `Trail.NearSpawn` (9) studs of the camera.
  - `stepVisuals` draws such a round only once it is `Trail.NearStart` (7) studs from the camera. Its trail starts
    there (`StartTrail`) and its ink head fades in over `NearFade` (3) studs; then it is drawn as usual.
  - A round that hits within that distance draws no trail; its impact plays as before. Drips wait for the round to
    show.
- `ShotVfx.nearReveal(distance) -> (shown, headTransparency)`: the pure rule.
- `ShotVfxConfig.Trail`: `NearSpawn = 9`, `NearStart = 7`, `NearFade = 3`.
- Third person is unchanged: the camera is a whole boom (18 studs) behind the body, so no round starts within 9 studs
  of it. The exception is a camera squeezed against a wall, where hiding the near end is welcome too.
- Spec: `AudioFX/TrailNearFade`.

Not changed: the muzzle splash. The "Gun muzzle VFX shot effect" session is moving it onto the visible barrel
(puppet Muzzle) in both views.

## Checksums ((h*31+byte) mod 2^32)

| Script | Before | Now |
|---|---|---|
| Shared.Config.ShotVfxConfig | 1453689318 | 1951078154 |
| ProjectileRenderer.ShotVfx | 465342333 | 1951535058 |
| Client.Rendering.ProjectileRenderer | 383114954 | 2536070174 |
| Tests AudioFX/TrailNearFade.spec (new) | | 697260818 |

Later pushes on top, by the "Gun muzzle VFX shot effect" session (the barrel muzzle shot and its review follow-up).
The near-fade code is intact in each:

| Script | After the first push | After the review follow-up |
|---|---|---|
| ShotVfxConfig | 333721275 | 333721275 |
| ShotVfx | 3844150036 | 3536379352 |
| ProjectileRenderer | 933386456 | 3405626399 |

The follow-up was checked by grep on 2026-10-11: `NearCamera` and `ShotVfx.nearReveal` are still in place.

Re-apply after a peer's push or a sync: pull the three into `code/received/` (exact bytes) and run
`python3 code/apply_near_fade.py`. Each anchor must match once. Then push with `code/new/push.lua` (bridge
`code/server.py`, port 8848).

## Checks
- Specs: AudioFX 165 / 0, Weapons 234 / 0.
- Playtest (rotation round, first person, LMB held 5 s): 252 trails started (yours and bots'). The nearest trail start
  was 6.4 studs from the camera, then 6.9, 7.1, 7.2... (before: ~2.4 for every shot of yours). The nearest visible
  round head was 6.4 studs. `live_firing_first_person.jpg`: no ribbon by the gun; the ink by the barrel is the muzzle
  splash (the muzzle-VFX session's work).
