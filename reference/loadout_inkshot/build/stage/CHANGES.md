# Stage session: LoadoutStage (InkShot Loadout build, 2026-10-15)

The big 3D gun in the middle of the InkShot Loadout and the stats card's small picture (CONTRACT.md "LoadoutStage",
PLAN.md D16 ★A, §6 M4 / M5 / M6 / M13). Two **new** scripts, nothing that existed was edited.

## Pushed (Studio `535378d6-…`, WIP place, Edit mode)

| Script | Bytes | Checksum `(h*31+byte) % 2^32` | Local copy |
|---|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LoadoutStage` (new ModuleScript, `--!strict`) | 31,355 | **1800108768** | `LoadoutStage.lua` |
| `ServerStorage.Tests.Lobby.LoadoutStage.spec` (new) | 26,848 | **2554640705** | `LoadoutStage.spec.lua` |

Re-read live after the push: both match. The modules it reuses are unchanged (checked after the push):
`LobbyController.WeaponPreview` 491842148, `LobbyController.WeaponModels` 2287490988, `Shared.Weapons.SkinLook`
3168613807. Their pulled copies (read-only references) are in `pull/`.

**Spec:** `RunDetailed({ Filter = "Lobby/LoadoutStage" })` → **21 passed, 0 failed, 0 skipped**, with Studio not
drawing. The first run had 2 failures in the spec's own timing (a sample taken after the ghost had correctly
gone, a bounce sampled too late); both tests fixed, the module didn't change.

## API (also the module header)

```lua
local LoadoutStage = require(LobbyController.LoadoutStage)
local stage = LoadoutStage.new(host, { LockImage = "rbxassetid://…"?, Layout = { WeaponPreview overrides }?, Icons = { [id] = asset }? })
stage.Preview                    -- the WeaponPreview while a 3D gun shows; nil while an icon / nothing shows (DevBridge "Drag")
stage:Show(itemId?, skinId?, { Locked = bool?, Soon = bool?, Kind = "Gun"|"Utility"|"Ability"|"Soon" }, "Swap" | "Instant")
stage:Unlock() -> boolean        -- the buy burst; false = nothing was locked
stage:Step(dt)                   -- every motion; no TweenService
stage:SetFrame({ Position?, Size? })   -- optional setter; nothing else ever writes the host's Size / Position
stage:GetPreview() -> WeaponPreview.Preview?   -- the object even while hidden
stage:Inspect() -> { ItemId, SkinId, Kind, Visual = "Model"|"Icon"|"None", Locked, Soon, Swapping, Dim, Flash,
    Padlock = { Visible, Drop, Alpha, Scale, Rotation }, Bursting, Shards, Bob, Sway, Tilt, Roll, Slide, Pop, Alpha,
    Ghost, Tint, HasModel, Look, Icon, PlaceholderLock, Now }
stage:Destroy()
local picture = LoadoutStage.picture(host, itemId?, skinId?)   -- :Set(itemId?, skinId?), :Inspect(), :Destroy()
```

Constants (all public, read by the spec): `LoadoutStage.Motion` (frozen; the preview's numbers), `.Design` (451 × 426,
the Select render box: design px → host scale), `.Icons` (not frozen), `.SoonIds`, `.IconCenter` / `.IconSize`
(0.44 / 0.64, the preview's ability box), `.PictureTilt` (-6°), `.PictureIconSize` (0.84), `.PreviewSway` (14°).

### Behaviour (times = `preview/src/loadout.js`)

- **Show** is a no-op for the same item + skin + state, so the binder can call it from every Refresh. The very first
  Show (or after `Show(nil)`) is always Instant. **Instant** moves nothing: no ghost, slide, tilt, pop, fade or
  padlock drop, the dim at its end value, and an unlock burst still playing is cut off; only the idle bob / sway keeps
  running from Step.
- **Swap (M4)**, 0.34 s: a still copy of the old picture (a cloned ViewportFrame, plus its grey copy if it was locked;
  or the icon) slides 60 px left and fades in the first 35 %; the new one starts at 15 %, from +70 px, tilted 8°,
  popping 0.9 → 1 (outBack 1.8, peaks ≈ 1.01), fading in over its first 30 %. A skin change swaps too.
- **Guns / grenade / RPG**: the live 3D model through `WeaponPreview.new(root, layout)` (drag / stick spin, wheel /
  pinch zoom, its 14° idle sway around -28°, so never end-on), skins through `WeaponModels.clone` → `SkinLook.apply`.
  One WeaponPreview is kept and `SetItem`-ed (the spin carries over between guns).
- **Abilities / Soon**: the 2D icon (below), the hidden preview drops its model.
- **Locked (M5)**: 0.22 s to grey 75 % + dark 45 % (`Viewport.ImageColor3`, `Ambient`, and a **Tint** ViewportFrame:
  an untextured grey copy of the gun, Ivory light / Dark dark, kept on the live model's pivot and camera each Step
  and blended over it — ImageColor3 alone can't desaturate a textured gun). The padlock drops 90 px (outBack 2.2,
  0.36 s, fades in over 0.1 s); every new locked item drops it again; locked → locked keeps the dim (no flicker).
  A locked ability icon is darkened and gets the padlock too. **Soon**: 60 % of the dim, no padlock.
- **Unlock (M6)**: padlock ×1.5, +18°, fades (0.3 s); 8 white shards fly 190 / 160 px out turning 220° and
  shrinking (0.02–0.52 s); the Tint goes white and opaque (flash, 0.05 + 0.35 s) while the colour comes back (0.3 s).
  If the binder's Refresh already showed the item unlocked, Unlock still bursts within 0.5 s (`Motion.Late`).
- **Idle (M13)**: the root bobs 6 px (3.2 s); the sway 1.6° (4.4 s) + the swap tilt roll the 3D model about the
  camera's view axis (same picture as a 2D rotation, and it doesn't depend on ViewportFrame + GuiObject.Rotation);
  icons and the padlock use `Rotation`.
- Step writes every property every frame, so `UiScreens.Transitions` restoring recorded transparencies after a fade
  can't leave a wrong value behind.

### What it builds under the host (every GuiObject AnchorPoint 0.5, 0.5, Scale sizes — the spec walks them all)

`host.LoadoutStage` (root, ZIndex host+1, attribute `LobbyRuntime`) → `Ghost` (Z+0) · `Live` (WeaponPreview's frame
Z+1: `Splat` (empty), `Viewport` (re-anchored 0.5 / 0.5, same box), `StagePop` UIScale, `Tint`) · `Icon` (Z+3,
`StagePop`) · `Padlock` (Z+5, 150 × 168 px, aspect-locked, `PadlockScale`; `Art` = `opts.LockImage`, or the drawn
placeholder `Body` / `ShackleL` / `ShackleR` / `ShackleTop` / `Keyhole`, black like the Figma padlock) · `Shard1-8`
(Z+8). `picture` adds `LobbyIcon` (WeaponModels.icon's ViewportFrame) or `StagePicture` (ImageLabel) to its host.

## Icon asset ids (found live)

| Item | Asset | Art | Source |
|---|---|---|---|
| TidalSlam | `rbxassetid://124187274230405` | white splash | `EquipController.EquipViewV2.Images` (Figma export, LIVE Equip v2) |
| InkTempest | `rbxassetid://117359846651815` | white rain cloud | `EquipViewV2.Images` |
| Soon1 (Ability 2) | `rbxassetid://91607049072825` | white rain cloud | HUD AbilityBar slot 1 icon (`Drafts.GameplayHUDScreen_PreGameplayNew…Ability1Btn.Icon`, `EquipViewV1.Images.InkTempest`) |
| Soon2 (Ability 3) | `rbxassetid://77976707559129` | white splash | HUD AbilityBar slots 2-3 icon (`EquipViewV1.Images.TidalSlam`) |

This matches the plan's preview (Tidal Slam = splash, Ink Tempest = rain cloud, soon slots = rain cloud / splash), so
Ability 1 and one Soon slot show the same kind of picture. Alternatives in WIP: the temp Weapons screen's
`Art.tornado` 129119888062121 / `Art.wind` 99361237968966 (coloured), and its yellow `Art.padlock` 136957181147772.
`ItemCatalog` has no icons; the live GameplayNew HUD has no `Abilities…Icon` images. Override per item with
`opts.Icons` or by assigning `LoadoutStage.Icons.X`.

## For the lead (wiring)

```lua
local stage = LoadoutStage.new(find(gui, "Screen.Render"), { LockImage = PADLOCK_ID })
local picture = LoadoutStage.picture(find(gui, "Screen.WeaponCard.Picture"), id, skin)
-- open:            stage:Show(id, skin, { Locked = not owned, Soon = soon, Kind = card.Kind }, "Instant")
-- pick / hover:    stage:Show(id, skin, { … }, "Swap");  picture:Set(id, skin)
-- bought:          stage:Unlock()   (before or within 0.5 s after the Refresh that shows it owned)
-- every frame:     stage:Step(dt)   (from the binder's Step)
-- unbind:          stage:Destroy(); picture:Destroy()
```
- `Kind` = `LoadoutModel.card(...).Kind` as is. Soon ids are `"Soon1"` / `"Soon2"` (`LoadoutModel.slotItem`).
- Hide or remove any Figma placeholder picture inside `Render` (the stage draws the gun). Don't clip `Render`
  (`ClipsDescendants`): the shards fly ~190 px out and the padlock starts 90 px above.
- The open rise (M1: up 40 px, 0.8 → 1) and the Home ↔ Select resize (M2: 368 × 347 ↔ 451 × 426) belong to the
  host: tween `Render` itself (or call `SetFrame` each frame). The px motion scales with the host.
- Drag-to-spin works on the `Live` frame (Active); nothing above it is Active.
- `stage.Preview` (lead's request, 2026-10-15): pass it through as `binder.Preview` for the DevBridge "Drag"
  (`Grab` / `Drag` / `Release` / `GetState`). It is nil while an ability icon or nothing shows. `stage:GetPreview()`
  returns the same object even while hidden (e.g. `SetColor` for a splat if you pass `Layout.Splat`).
- Show / Step / Unlock never write the host's Size / Position; tween `Render` freely.

## Verified / not verified

- ✅ Compiles (`loadstring`), pushed and re-read by checksum, spec 19 / 19: anchors + scale sizes on every object
  (live, ghost, tint, padlock, shards), gun = live model with the skin's look (`SkinLook.current`), grenade = model,
  abilities / Soon icons + Soon dim + no padlock, icons are asset ids + `opts.Icons`, unknown / nil items, `LockImage`
  vs placeholder, swap times (0 / 0.06 / 0.1955 / done: slide, tilt, pop overshoot, fades, ghost gone at 0.12 s), skin
  swap, Instant and repeat no-ops, gun → icon swap, lock dim + padlock drop + bounce (> 1.05) + Tint grey / transparency
  / camera / pivot, Instant lock at rest, re-drop rules, locked ability, unlock burst (scale, alpha, spin, flash, dim,
  shard 1 position / fade, Tint whitening, cleanup), late Unlock window, idle bob / sway, 60 small steps = 1 big step,
  the 3D roll's angle (1.6°) and axis (the camera's view axis), `picture` (render / icon / Soon dim / skin key / none /
  Destroy), `Destroy` + calls after it, `SetFrame`, no TweenService; then (lead's additions) `stage.Preview` = the
  WeaponPreview for guns / nil for icons, none, after Destroy, with Grab / Drag / Release turning it, and Instant = no
  motion at all + a running burst cut off + the host's Size / Position never written.
- ❌ **No screen capture**: Studio was in the background the whole session (0 RenderStepped frames in 0.5 s), so the
  Edit-mode visual check fell back to layout / attributes (the spec). Not seen on screen: how the grey Tint blend and
  the white flash look on the real guns, the placeholder padlock's proportions, and the 4 icons at stage size.
- ❌ Icon loading: a `ContentProvider:PreloadAsync` probe of the 4 ids never returned while Studio was throttled
  (the web thumbnails of the two Equip v2 ids say "Pending"; the two HUD ids load as thumbnails). The two Equip v2
  ids are what the LIVE Equip v2 frame shows. That probe's thread is still parked in Studio; if Studio draws again
  it may write the attribute `LoadoutStageIconProbe` (the load results) on `ServerStorage.DevTools`: read it, then
  delete it (I cleared it at the end; nothing else uses it).
- Live playtest: the lead's.

## Rollback

Delete the two new scripts (nothing else references them until the lead's V2 binder does).

## Update 2026-10-15 (lead's request)

`stage.Preview` added (the WeaponPreview while a 3D gun shows, nil otherwise); `Show(..., "Instant")` now also cuts
off a running unlock burst, so Instant moves nothing; documented that only `SetFrame` writes the host. Pushed over
3148230296 / 2958721200 (checked first) → **1800108768** / **2554640705**; spec 21 / 0 / 0.
