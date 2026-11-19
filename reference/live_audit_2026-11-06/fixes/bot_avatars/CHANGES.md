# Bot avatars: no broken items (2026-11-06, live-audit fix)

**Request.** The lead, relaying the user's "Fix them": bots must not wear accessories or items whose assets fail to
load. It came from `../../assets_permissions.md` B1.

## Cause
Bots wear real users' avatars: random users, and 40 % friends of the humans present (`AvatarConfig.Friends`). Those
avatars are fetched with `GetHumanoidDescriptionFromUserId` and built with `CreateHumanoidModelFromDescription`. LiamBorn
has 127 friends, measured in Edit on 11-06:

- **Roblox's own "Brown Hair" (62234425, 2011, from the Man bundle).** It builds as `Hat1`, and its MeshPart
  `TextureID` is `http://www.roblox.com/asset/?id=81504106`. That id is a MESH ("TX_MaleChunk_Hero"), so every client
  logs "Request asset was not found" and draws the hair untextured.
  - 2 friends wear it: 6091155179 and 98476916.
  - "KittyEars - MP" (413143035, also a mesh used as a texture) is the same kind of bug, seen in older logs.
- **A moderated catalog item: 113749057944064,** worn by friend 1199429781.
  - Roblox leaves it out of the build, so nothing looks wrong.
  - The server logs "Asset is not approved for the requester".
  - Random users bring more of these: 1668310, 1565204 … 7152939724.
- **Rest of the sample.** All 453 other legacy-format content ids of the 127 friends are fine: textures are Images
  and meshes are Meshes.

## Approach: (a) + (b), both off a bot's spawn path
- **(b) Deny list.** `AvatarConfig.AssetVetting.DenyIds` holds the 18 ids seen failing in the WIP logs: the 2 meshes
  used as textures, plus 16 moderated ids. They are dropped at once, with no lookup.
- **(a) Content check of built bot templates.** This is `AssetVetting.VetTemplate`, run from `AvatarService`'s build
  jobs: `buildFrom`, and the LookStage prebuilt looks. An accessory is destroyed when any of its mesh or texture ids
  is broken.
  - "Broken" means deny-listed, missing per `GetProductInfo`, or of the wrong type. A texture must be an Image (1); a
    mesh must be a Mesh (4) or MeshPart (40).
  - With `LegacyContentOnly`, only legacy `http://www.roblox.com/asset/?id=` content is looked up. Every broken id
    seen is legacy, and that is only about 3.6 ids per avatar.
  - Each id is looked up once per server (cached). The lookups share a budget of 60 per minute, at most 16 per look,
    run in parallel and waited for at most 2 s.
  - If a lookup is throttled or times out, the accessory stays (fail open) and the id is asked again next time.
  - The template's `AccessoryCount` and `DroppedAccessories` attributes are updated.
- **Pooled descriptions.** `AvatarPool` gained a `Vet` option, run in its background loop. `AvatarService` passes
  `AssetVetting.VetDescription`, which removes deny-listed catalog items. With CheckItems off it never yields.
- **Why the catalog items aren't looked up (`CheckItems = false`).** GetProductInfo answers HTTP 400 for valid
  off-sale items too.
  - On the 127 friends it flagged 15 items, and 14 of those render fine: thumbnails "Completed", and they built with
    no load error.
  - Truly moderated items are already left out of the build by Roblox, so looking them up only costs log noise.
  - The content check doesn't have this problem: 0 false flags in 453 legacy content ids.
- **Why not (b) alone.** A deny list only knows the ids seen so far. The type check catches any other mesh-as-texture
  item, the same way it found Brown Hair, without a list.
- **Spawn timing is unchanged.**
  - Bots spawn with the Default or a prebuilt look, and nothing on the spawn path waits for a template
    (`WaitForTemplate` is used only by specs).
  - The pool's Vet doesn't yield.
  - VetTemplate yields only for uncached legacy ids: 0.12 s measured the first time, 0.00 s cached.
- **Players' own avatars are untouched.**

## Files (Edit mode, WIP; checksum = (h*31+byte) mod 2^32)
| File | Before | After |
|---|---|---|
| `ServerScriptService.Server.Services.AvatarService` | 1210953055 | 3799411335 |
| `…AvatarService.AvatarPool` | 3241215553 | 1393478389 |
| `ReplicatedStorage.Shared.Config.AvatarConfig` | 998652054 | 600955666 |
| `…AvatarService.AssetVetting` (new) | – | 3676858133 |
| `ServerStorage.Tests.Avatars.AssetVetting.spec` (new) | – | 423294695 |

`before/` and `after/` hold exact copies, checked against these checksums; `*.diff` are the diffs. `AvatarPool.spec`
is unchanged; its before copy is kept only for reference.

**What changed in the existing files:**
- `AvatarService`:
  - requires `AssetVetting`;
  - `vetTemplate()` is called in `buildFrom` and in the prebuilt-look build;
  - a vetter is created in Init, and `Vet = vetDescription` is passed to both pools;
  - new `:GetVettingStats()`.
- `AvatarPool`: `Options.Vet`. Step calls it after the blank check and skips a look that vetting leaves blank.
- `AvatarConfig`: new `AssetVetting` table.

## Tests
- `Avatars`: 63 / 0 / 1 skipped (the Play-mode integration spec).
- `AssetVetting`: 9 / 0 / 0.
- `Bots`: 118 / 0 / 10.
- `Avatar`: 94 / 0 / 2.
- The new spec `Avatars/AssetVetting.spec` covers:
  - content id parsing;
  - Brown Hair dropped with the good accessories kept;
  - deny list in any format, with no lookup;
  - moderated content dropped; an unknown answer kept and asked again;
  - one lookup per id, none for modern content;
  - the per-minute and per-look budgets;
  - description item removal: accessory list, legacy properties, clothing;
  - AvatarPool's Vet and the blank skip;
  - the config switches and the deny list.

## Studio check (Edit, no playtest)
- **Exact config, the 3 friends:**
  - 1199429781 loses 113749057944064;
  - 98476916 and 6091155179 lose `Hat1` (Brown Hair);
  - none of the 18 ids is left in their descriptions or templates;
  - 5 lookups in total.
- **Full pass: all 127 friends** (budget raised to 600/min for this one burst):
  - 127 builds, 0 failures;
  - 127 unique legacy accessory-content lookups: 0 missing, 0 unknown, 0 throttled;
  - exactly 1 item removed (113749057944064) and 2 accessories dropped (the two Brown Hairs);
  - no other look changed (0 false positives), and none of the 18 ids is left anywhere.

**Recipe.**
1. `F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()`, then require `AssetVetting`,
   `TemplateBuilder` and `AvatarConfig` through `F.new()`.
2. `d = Players:GetHumanoidDescriptionFromUserId(98476916)`; `v = AssetVetting.new({...AvatarConfig.AssetVetting})`.
3. `v:VetDescription(d)`; `m = TemplateBuilder.build(d, {CombatantId=0, UserId=0, Kind="Bot", Source="Friend"})`;
   `v:VetTemplate(m)` returns 1.
4. Scan m's MeshId / TextureID values: no 81504106.

In a playtest, `AvatarService:GetVettingStats()` on the server shows the drops.

## Rollback
`AvatarConfig.AssetVetting.Enabled = false` restores the old behaviour: no vetter, the pools get nothing to call. For
a full code rollback, restore the `before/` copies and delete `AvatarService.AssetVetting` and
`Tests.Avatars.AssetVetting.spec`.

## Owed
- **Publish.**
- **Live check:** a lobby or match client log with no `81504106` / `Hat1` errors. The server log should have fewer
  "not approved" lines; only deny-listed ids are removed before the build.
