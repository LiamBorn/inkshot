# UI preloaded for gameplay (WIP place, 2026-10-10)

User request: "Fix this UI's need to be preloaded in the during the gameplay".

## Before

Only the sounds (AudioController), the lobby showroom and the shot VFX preloaded their assets. Every HUD and
death-screen picture, the gun models drawn as HUD sketches, and every avatar headshot were fetched the first time they
were drawn, so they popped in mid-match: the death screen, the kill banner, the respawn wipe, the enemy bars, the
kill-bar faces and the killer's photo.

## Now: `Client.UI.UiPreload`, started by `UiScreens` once the screens are bound

| What | How |
|---|---|
| Every picture in the 14 bound designer screens, including the parts hidden until their moment | Through the instance that holds it (the first ImageLabel / ImageButton / Decal per id) |
| The HUD's gun models (`ReplicatedStorage.WeaponModels`: weapon bar, kill feed and loadout sketches) | Their MeshParts / SpecialMeshes / textures, as instances |
| Every combatant's avatar headshot (`AvatarUserId`, else `UserId`) | The same `rbxthumb://type=AvatarHeadShot&id=…&w=150&h=150` url the kill bar, death screen and map build; as records appear or change |

- **Background only:** 40 items per batch, with a frame between batches, so no frame is blocked. Each id loads once.
- **Retry:** a failed one is tried once more `RetryDelay` 5 s after the queue drains (timeouts on a slow boot).
- **Why instances, not strings:** a bare `rbxassetid://` string comes back as **Failure**, because ContentProvider can't
  tell it's an image. The first live try reported 248 of 266 failed. The holder instance loads it, and headshot urls
  load as strings.
- **Log line:** "[UiScreens] preloaded N UI asset(s) in X s (F failed)".
- **DevBridge:** UiScreens `DevBridge:Invoke("Preload")` (and `"State".Preload`) returns `{ Queued, Loaded, Failed,
  Retried, Pending, Headshots, Done }`.
- **Shutdown:** `UiScreens:Stop()` stops it.
- **Not touched:** it never shows, hides or moves a screen. It only warms content.

## Scripts

| Script | Before | After |
|---|---|---|
| `StarterPlayerScripts.Client.UI.UiPreload` | new | 3642113439 |
| `StarterPlayerScripts.Client.Controllers.UiScreens` | 1992219810 | 623853487 |
| `Tests.UIKit.UiPreload.spec` | new | 1868012134 |

The spec has 6 tests:
- `collect` / `targets` (deduped, hidden parts, skips empty and built-in);
- the headshot url;
- batches and once-only, with instances for pictures and strings for headshots;
- headshots following new and changed records;
- `Stop`;
- a failed batch counted and retried once;
- a failure retried once, then given up;
- the live templates covering the death screen's border, the damage arrow, the respawn wipe and the gun models.

Local: `code/received`, `code/new`, `code/UiScreens.patch`.

## Verified

- **Tests:** UIKit/UiPreload 6, UIKit/UiScreens 14, UIKit/Contracts 9 and Core 213 passed, 0 failed.
- **Playtest 1** (strings): 248 of 266 failed. This found the string problem.
- **Playtest 2** (instances): 324 loaded, 17 failed. A re-run of the same targets loaded all of them, so the failures
  were transient. That's why the retry was added.
- **Playtest 3** (final):
  - **Preload:** done 3.6 s after boot: 248 items, 344 assets loaded, 0 failed, 0 retried, 11 headshots.
  - **Lobby card:** the bundle card still popped on join (`Showroom.State.CardOpen`).
  - **Splat and respawn:** after deploying, a real splat. The death screen showed at once, and the respawn wipe and
    respawn ran with no warnings or errors in the log.
  - **Headshot timing:** a preloaded headshot showed in **0.06 s**, a never-seen one in 0.20 s.
