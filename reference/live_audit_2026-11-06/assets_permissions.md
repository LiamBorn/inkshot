# Assets and permissions: live vs Studio (2026-11-06)

Read-only audit of WIP (place 116196356143708, universe 10768615314, group 342089293). The Studio user was LiamBorn
(68666864). Full id list: `asset_ids.json` (same folder), one row per (type, creator, level, where used).

## How it was checked
- **Instances.** Edit-mode scan of 33,315 instances: Animation, Sound, AudioPlayer, MeshPart, SpecialMesh, Decal,
  Texture, ImageLabel/Button, ParticleEmitter, Beam, Trail, SurfaceAppearance, Sky, StringValue, HumanoidDescription,
  attributes holding `rbxassetid://`, and FontFace families.
- **Scripts.** 1,712 sources scanned for `rbxassetid://`, `asset/?id=` and `AudioConfig` `sample(<id>)` numbers.
- **Owners.** `MarketplaceService:GetProductInfo` on all 1,525 ids. 14 of them are not assets: small numbers from
  specs, which the regex picked up.
- **Moderation and privacy.** The public thumbnails API (`thumbnails.roblox.com/v1/assets`, anonymous, 3 passes). Its
  placeholder names tell "PrivateImage" (private), "UnknownImage" (archived) and "UnapprovedImage" (moderated) apart.
- **Loading.** `ContentProvider:PreloadAsync` in Edit, as LiamBorn: the 25 live UI templates plus WeaponModels, every
  id used by code (through unparented holders), maps, FPS rigs, Lighting, Workspace and ReplicatedFirst.
- **Logs.**
  - The 6 WIP live client logs, `~/Library/Logs/Roblox/*Player*_last.log`, from 10-17 to 11-07. The newest is the
    11-07 00:39Z session as LiamBorn: lobby, then a match on Tidewater.
  - The Studio logs.

**Inventory: 1,511 real asset ids.**

| Kind | Count | Owners |
|---|---|---|
| Image | 1,400 | LiamBorn 1,118, the group 12, nightycode 2, third parties 268 |
| Audio | 71 | ProSoundEffects 40, APMOfficial 11, MintyUltra 13, Roblox 5, DailySoundsFX 1, 123m_u123 1 |
| Mesh | 31 | the group 20, SCHLEEMPH (FPS template) 11 |
| Animation | 8 | Roblox (creator 1) 8 |
| Model | 1 | Toolbox (a spec only) |

The 1,400 images by where they are used:
- **Live: 705.**
  - LiamBorn 673, the group 12, nightycode 2.
  - Third parties 18: the FPS template textures, the sky, ShotVfx textures and map textures.
- **Only in `StarterGui.UI.Drafts`: 445**, all LiamBorn.
- **Not live: 250.** The ServerStorage VFX-pack backup, DevTools and specs.

## 1. Live-only: confirmed
None. The only live tester so far has been LiamBorn, and nothing failed for that account:
- The 11-07 live client log has zero `DFLog::AssetProvider` errors. Logs from other games do record these errors,
  e.g. `AssetDelivery403InvalidPermission`.
- The match preloaded 576 UI assets with 0 failures.

## 2. Live-only: suspected

### S1 (M): two private textures owned by nightycode on live maps
The ids are **120664693107851** and **112929180509646**.
- **Evidence.**
  - The thumbnails API returns `state Completed`, placeholder `PrivateImage` for both. Every other live image is a
    normal `Image`.
  - **120664693107851** is the base-forcefield stripe:
    - the Beams of `ServerStorage.Maps.TidewaterPlaza`, `TestingMap` and `SpecArena`;
    - `ReplicatedStorage.Shared.Config.BaseFieldConfig:119`, `Build.StripeTexture`, which only the map builder uses.
  - **112929180509646** is the `TestingMap.Interactables.JumpBoost.Part.Texture` (the pad arrows).
  - The 10-12 audit saw them "refuse anonymous access". This is why.
- **Why it may still work.**
  - LiamBorn is not their owner, yet they loaded in Studio Edit (PreloadAsync Success).
  - The 11-07 live Tidewater match as LiamBorn logged no asset errors.
  - So the universe probably has use rights. LiamBorn is a group editor, though, so a player outside the group has
    never been checked.
- **Live symptom if refused:** base forcefields lose their scrolling stripes, and the TestingMap jump pads lose
  their arrows. The rest still works.
- **Repro:** not possible in Studio, which is lenient for editors. Run
  `curl "https://thumbnails.roblox.com/v1/assets?assetIds=120664693107851,112929180509646&size=150x150&format=Png"`
  to see `PrivateImage`, then join live from a non-member account.
- **Fix sketch:** either step removes the risk.
  - Re-upload both textures with the group as creator, then swap the ids in the 3 maps plus `BaseFieldConfig:119`.
  - Or, in Creator Hub, make them public or grant universe 10768615314.

### S2 (L): FPS template sounds are private third-party audio
- **The 13 sounds:** 17682714653, 715119, 716783, 717390, 717634, 717977, 718926, 720424, 720701, 721374, 721729,
  723174, 727512.
  - They are `AudioConfig:102-116`, `Tpl*` samples behind the 13 `Fps*` cues.
  - They also exist as `ReplicatedStorage.FPSViewModels.Sounds` AudioPlayers.
- **Owner:** MintyUltra (user 1628829780). The assets are named `Audio/LaserTagTemplate_*` and have
  `IsPublicDomain=false`.
  - The comment at `AudioConfig:74-75` says the creator is "Templates", which is wrong.
  - All 56 other live audio ids are `IsPublicDomain=true`.
- **Evidence that it works live:**
  - These sounds loaded in Studio for a non-owner on 11-03.
  - `AudioController:1366-1379` preloads every sample at boot.
  - The 11-07 live boot logged no 403. That build is from 11-04 or later, since `MissionsController` is in the live
    boot list, so it is after the 11-03 port.
- **Residual risk:** someone else's private audio, which Roblox or MintyUltra can revoke.
- **Symptom if revoked:** first person goes silent on equip, mag in/out and charger. Shot sounds are already off
  (`ShotSounds`).
- **Fix sketch:** none needed now. Optionally swap them for public ProSoundEffects samples and correct the comment.

### S3 (L): the lobby's "preloaded … (2 failed)"
This is not a template or config image.
- In Edit, all 560 content ids of the 25 live templates plus WeaponModels loaded with 0 failures, and so did all 233
  image ids set by code.
- `Failed` counts failure reports (`UiPreload:181-203`). One item that fails its try and its single retry gives 2,
  and the counts seen are always even: 2, 4, 6.
- The failures happen only on lobby boots. The 11-07 live run was 582 (2) in the lobby and 576 (0) in the match. In
  Studio the results alternate 2 / 0 between runs.
- **Most likely cause:** content that only exists at run time, mainly the combatants' headshot thumbnails
  (`UiPreload:258-285`). Bots wear real users' avatars: random users, or 40 % friends of the humans
  (`AvatarConfig:66-105`).
  - In 3 of the 4 (2 failed) Studio runs checked, moderated avatar items were logged just before. The 4th had only
    the 81504106 hat failures.
  - The 0-failed runs had no moderated items logged.
- **Not pinned:** UiPreload keeps no ids.
- **Fix sketch:** keep the last N failed content ids in `UiPreload.Inspect()` and print them with the `preloaded`
  line in `UiScreens:354`, then read the next live log. Show a fallback picture when a bot's headshot fails.

## 3. Broken everywhere

### B1 (L): 81504106 and 1668310
**Nothing in the place references either id.** Both come from the avatars that bots wear, built through
`AvatarService:183` / `AvatarPool:106` `GetHumanoidDescriptionFromUserId` and then the client puppets:

- **81504106** is a Roblox-owned MESH, "TX_MaleChunk_Hero" (2012). Some avatar's classic "Hat1" uses it as its
  Handle `TextureId`, so it is fetched as an image and 404s.
  - The log line reads `load failed in Workspace.CharacterVisuals.Puppet_N.Kid.Hat1.Handle.TextureId` (and in `.Parked.Kid`).
  - 130 log lines in total, recurring on 10-17, 10-18, 10-21 and 11-06/07.
- **1668310** is moderated (`AssetDelivery403Moderated`, "not approved for the requester"; GetProductInfo HTTP 400).
  - These ids are moderated the same way: 1565204, 1588533, 1593591, 1593733, 1608490, 1621084, 1625491, 1657047,
    1705275, 1739562, 1775687, 1821394, 6652573611, 7152939724 and 113749057944064.
  - They are logged 1-2 s after `[RotationService] rotation on`, while the bots are dressed.
- **Why they recur:** the same items come back on different days. That points to the avatars of LiamBorn's friends
  (`AvatarConfig.Friends`, Share 0.4) rather than random users.
- **Symptom:** an untextured hat or a missing item on a bot. Live players get their own friends' avatars, so the
  failing ids will differ.
- **Fix:** optional. Drop accessories whose texture fails, or skip legacy Hat accessories in the template builder.

### Other cheap issues
- **B2 (L): map vote pictures are never warmed.** `MapVotingScreenV2:1187-1201` preloads `MapPictures`' 7 ids as bare
  strings.
  - Tested in Edit: all 7 report `Failure`. The same ids load through ImageLabel holders.
  - The vote pictures can pop in the first time. Fix: preload holder instances, the way UiPreload does.
- **B3 (L): layered clothing doesn't fit some avatars.** "Wrap-deformer fetching meshes resulted in error" appears 30
  times per live session and in Studio too. It is avatar layered clothing, and it was not investigated further.
- **B4 (info): Studio-only noise, absent from the live logs.**
  - 203785492, the audio "Pop Close Sound" by Zyleak, is requested with the wrong type at every Studio playtest
    start. It is not in the place; a plugin is likely.
  - Also `Font family rbxassetid://1` and the TitanOne "Temp read failed".

## 4. Needs the user
- **Join from an account outside the group** (not LiamBorn, not nightycode). On Tidewater or TestingMap, check:
  - the base-forcefield stripes and the jump pad arrows (S1);
  - the first-person equip and reload sounds (S2);
  - the client log has no `AssetDelivery403`.
- **Decide on S1:** re-upload the 2 private textures as the group, or grant the universe.
- **Structural (not urgent):** all 1,118 UI and VFX images belong to LiamBorn's personal account.
  - If that account or its assets are ever moderated or archived, the UI blanks.
  - Future art uploaded with the group as creator (Open Cloud creator = group 342089293) removes that single point
    of failure.
- **Out of my area, seen in passing:** `ShopCatalog:141` has `InkAK_Chalk = 1234567890`, which looks like a
  placeholder product id.

## 5. Checked and fine
- **Animations (8): all are Roblox-owned (creator 1),** so any experience can play them. They are the FPS template's
  AutoBlaster and Blaster Idle, Equip, Shoot and Reload:
  - AutoBlaster: 17649922695 / 17649933851 / 17649937140 / 17649942928;
  - Blaster: 17650466245 / 17650548633 / 17650473461 / 17650688812.
  - They are played only by `CharacterVisualController.FpsViewModel:415-431`, the only `LoadAnimation` in the game.
  - There are no other AnimationIds. The kid, squid, emotes, gun inspect and lobby are procedural.
  - `RBX_ANIMSAVES`' KeyframeSequence is unused, and HumanoidDescription animation ids are never played.
  - The 11-07 live match shows animation streams opening with no errors.
- **Audio.** The 56 other live ids are public: ProSoundEffects 40, APMOfficial 11, Roblox 4, DailySoundsFX 1. The
  10-12 preload fix is still in (`AudioController.PreloadSounds`, Sound instances).
- **Meshes (31).**
  - 20 are owned by the group: Ivory Arsenal WeaponModels 14, KoiCrate 3, `Workspace.Weapons` 3.
  - 11 come from the FPS template (SCHLEEMPH). Those parts are hidden under GunLook "Weapon".
  - No Blender FBX meshes are in the place: the cyan blaster isn't imported, and Tidewater is built from Parts.
- **Images.**
  - Every live image is approved and public on the thumbnails API, except S1.
  - PreloadAsync gave 0 real failures across all live roots and code ids.
  - The ShotVfxConfig third-party textures (purpl3_dev, PrimeVoxel, rider286, Yuruzuu) still load.
  - The archived 13980004222 ("Requested asset is archived") sits only in
    `ServerStorage.WorkspaceVfxPack_Moved_2026-10-12`, which doesn't replicate.
- **Fonts.** 18 families, all built-in `rbxasset://fonts/families/*.json`, and all load. There are no custom FontFace
  asset ids.
- **Code that fetches assets.** No Packages (0 PackageLink), no InsertService, LoadAsset or GetObjects, and no
  `require(assetId)`.
- **Drafts.** `UiTemplateService:82-98` moves the whole `StarterGui.UI`, Drafts included (15,407 instances), to
  `ReplicatedStorage.UITemplates`. Draft images load only if a binder clones them, so this is a size issue, not a
  permission one.

## Could not verify
- Whether user-owned or private assets load for a player outside the group. Studio can't show it, and no second
  account was available.
- The exact item behind "(2 failed)": no ids are recorded, and no playtest was allowed.
- Archived status through GetProductInfo, which doesn't expose it. The thumbnails API and PreloadAsync were used
  instead.
- The Creator Hub permission grants for the audio and the private textures, which need the user's login.

The scan left a few hundred KB of `_G.AA` data in the Studio Edit Lua state. It also left 60 `AAJ…` print lines in
Output: that is how `asset_ids.json` was exported, since localhost HTTP is blocked. No instance was changed.
