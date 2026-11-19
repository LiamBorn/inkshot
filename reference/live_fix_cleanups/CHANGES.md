# Live-audit cleanups (2026-10-12)

Three fixes from `reference/live_audit_2026-10-12/FINDINGS.md`, section "Broken everywhere". All were made in the WIP place in Studio (Edit mode); nothing is live until the place is published. `before/` and `after/` hold exact copies of every script that changed (the checksum is `(h*31+byte) mod 2^32`). `rollback.lua` restores everything; it only restores a script that still has the "after" checksum.

| Script | Before | After |
|---|---|---|
| StarterPlayerScripts.Client.Controllers.AudioController | 2850876859 | 4268237880 |
| …UIController.Menus | 3393581508 | 61899855 |
| …UIController.Menus.Screens.Profile | 2559263721 | 2815204930 |
| …UIController.Menus.Model.ProfileModel | 1131514127 | 2014978341 |
| ServerStorage.Tests.Menus.RecentMatchesView.spec | 3505428648 | 528911765 |
| ServerStorage.Tests.AudioFX.SamplePreload.spec (new) | none | 1225270995 |

## 1. Sound warm-up (AudioController)

- **Problem:** `Start` called `ContentProvider:PreloadAsync(ids)` with bare id strings for every `AudioConfig.Samples` entry. PreloadAsync can't tell what a bare string is, so it fetched the samples as images. Each one failed with AssetDelivery 403 IncorrectAssetType, including the built-in `rbxasset://sounds/impact_water.mp3`. The first play of each cue still loaded late.
- **Fix:**
  - New `AudioController.PreloadSounds(samples): { Sound }` makes one silent, unparented Sound per distinct non-empty id.
  - `Start` preloads those Sound instances, still in its own `task.spawn` and still pcall-protected, then destroys them. They are never parented or played.
- **Check in Edit mode:** PreloadAsync on the 57 catalog Sounds gave Success for all 57 (0 failures, about 1 s).
- **New spec `AudioFX/SamplePreload`** (3 tests):
  - one Sound per distinct id, empty ids skipped, unparented, volume 0;
  - covers the whole catalog;
  - the source preloads `sounds`, not `ids`.

## 2. Workspace.Model moved to ServerStorage

- **What it was:** an unused dev VFX pack.
  - 941 descendants: 281 ParticleEmitters, 21 Beams, 239 Parts (113 unanchored), 5 rigs, and 1 Sound (`rbxassetid://5540424854`).
  - Bounding box centre (4900, 895.5, 3936.2), size 370 × 26 × 296. Pivot is the same point. It was child 2 of 8 in Workspace.
- **No dependencies found:**
  - None of the 1311 scripts reference it: no `workspace.Model`, `FindFirstChild("Model")`, `WaitForChild("Model")` or `workspace["Model"]`, and none of its child names ("Particle Storage", "vfx pack", "stravant").
  - Nothing outside it points in through ObjectValue, Weld, Beam, Adornee or PrimaryPart, and nothing inside points out.
  - It has no CollectionService tags and contains no scripts.
- **Not the same as ServerStorage.Model:** ServerStorage.Model is the shot-VFX pack (commSplats2, 38 descendants, used by ShotVfx). The two packs share no descendant paths, so ServerStorage.Model was left untouched.
- **New path:** `ServerStorage["WorkspaceVfxPack_Moved_2026-10-12"].Model` (941 descendants; nothing deleted).
  - The folder's attributes record the old location: `OldParent = "Workspace"`, `OldName = "Model"`, `OldPivot = CFrame`, `Descendants = 941`, plus `Why`.
- **No undo step:** `ChangeHistoryService:TryBeginRecording` returned nil from execute_luau, as it did on 2026-10-08, so Studio's undo history has no entry for this move. Use `rollback.lua` or move it back by hand.

## 3. Profile "N min ago" uses the server clock

- **Problem:** two client places used the player's PC clock:
  - `Screens/Profile` measured "ago" from `os.time()`;
  - `Menus.onResults` stamped this session's rows with `EndedAt = os.time()`.
  
  The saved rows are stamped by the server (Progression `_now = os.time`). A wrong PC clock skewed "N min ago" and the order of saved rows against session rows.
- **Fix:**
  - New `ProfileModel.now()` returns `math.floor(Workspace:GetServerTimeNow())`, which uses the same unix epoch as the server's `os.time()`.
  - Profile now uses `local now = ProfileModel.now()`.
  - Menus now uses `EndedAt = ProfileModel.now()`.
- **Spec `Menus/RecentMatchesView`:**
  - The screen test now uses `ProfileModel.now()` and a shared `mountProfile` helper.
  - New: "now is the server clock in whole seconds".
  - New: a source check that the screen and the session rows read `ProfileModel.now`, never `os.time()`.
  - The test runner's modules are frozen, so the clock can't be swapped in a spec.
- **Left alone:** `Menus.MenuTypes` line 34 still says the EndedAt comment is "client os.time()". That script was outside this fix's scope, so the comment is now stale.

## Specs (filtered only)

- `Menus`: 148 passed, 0 failed, 2 skipped.
- `AudioFX`: 174 passed, 0 failed, 1 skipped. It includes SamplePreload, which passes alone (3/0/0).
- `Loading/LoadingGate`: 6 passed, 0 failed (it requires AudioController).

## Live checks owed (after publish)

- Client boot log: the AssetDelivery 403 / IncorrectAssetType errors for the audio ids (52 per boot in the audit) should be gone, and there should be no "sample preload failed" warning.
- The first shot or hit sound plays on time.
- Workspace no longer has `Model`: the client's instance count drops by about 941, and the archived texture 13980004222 and sound 5540424854 are no longer requested.
- PROFILE "N min ago" is right on a PC whose clock is wrong. This can only be tested by changing the OS clock.

## Rollback

Serve this folder (`python3 -m http.server 8917` here) and run `rollback.lua` in Studio (Edit). It does three things:

- Restores the 5 changed scripts from `before/`, each only if it still has the "after" checksum.
- Deletes `SamplePreload.spec`.
- Parents `ServerStorage["WorkspaceVfxPack_Moved_2026-10-12"].Model` back to Workspace (at `OldPivot`) and removes the folder.
