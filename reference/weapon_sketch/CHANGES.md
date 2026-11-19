# Weapon bar: white sketch icons (WIP place, 2026-10-08)

## The request

> Within the Gameplay UI, redesign the weapon bar.
> 1. When a gun is selected it'll look white
> 2. When a gun is not selected it'll be faded out
>
> So please remake the icons of the guns to look like this as a sketch

The reference is `reference_weapon_bar.png`:
- The selected gun is a flat white silhouette.
- The others are faded grey silhouettes.
- The keys (1 / 2 / 3) sit on the right.

## What changed

The weapon bar is `GameplayHUDScreen.Screen.Loadout`, Item1-3. Each slot still draws its gun from the real 3D model
(`ReplicatedStorage.WeaponModels`), so every gun, including new ones, gets the look automatically. It is now drawn
as a sketch:
- every part is white, with no textures or SurfaceAppearances;
- it is lit only by white ambient light, so it's a flat white silhouette with no shading.

| State | Look |
|---|---|
| **Selected** | White, fully opaque. The slot keeps its slight grow (1.1). |
| **Not selected** | Faded: grey (150, 150, 162) at 35 % transparency. The slot keeps its slight shrink (0.94). |

- **Shadow:** a faint dark copy of the sketch sits 2-3 px down-right (`WeaponShadow`, 70 % transparent; fainter
  for faded slots). Our maps are mostly white, and without it the white gun disappeared against white walls.
- **Unchanged:** the key caps (white caps, as Settings / Reload use), the slot sizes and positions, the touch layout,
  and the kill feed and death-card weapon pictures (still the normal render).
- **First try:** the faded guns were grey (196, 196, 206) at 50 % and nearly vanished on the white floor (see the
  playtest). They were made darker and less see-through, like the reference.

## Scripts

| Script | Before | After |
|---|---|---|
| `MatchHud.WeaponIcon` | 3907021762 | 3876377206 |
| `MatchHud.Screens.GameplayScreen` | 889398438 | 282623421 |
| `Tests/Hud/HudScreens.spec` | 995320658 | 4210926849 |

Checksums are `(h*31+byte) mod 2^32`.

**GameplayScreen and the other session's edit:** "UI element tweening" pushed an ammo-gauge bubbles edit
(3719933093) on top of my first push (694860969). My second change was rebased onto it:
`code/GameplayScreen.rebased_before.lua` → `code/GameplayScreen.lua`.

**`WeaponIcon`:**
- `Set(container, weaponId, size, style?)`, where style is `"Sketch"` or the default `"Model"`.
- The cache key includes the style.
- The sketch recolours its clone, sets the view's light (Ambient white, LightColor black), and adds the
  `WeaponShadow` view: its own clone and camera, kept in step by `frame`, `SetTint` and `Clear`.

**`GameplayScreen._stepItems`:**
- `WeaponIcon.Set(…, "Sketch")`.
- Tint: white / 0 when selected, `ITEM_IDLE_COLOR` / `ITEM_IDLE_TRANSPARENCY` otherwise.

**`HudScreens.spec`** has a new test, "draws the weapon bar's guns as white sketches". For each slot with a model:
- the view has white Ambient and black LightColor;
- every part is white, with no textures;
- the shadow is black, behind the view and fainter;
- the selected slot is white / 0, the others 0.35 and grey.

## Verified

- **Tests:** Hud 170/0/3; full suite **3309 passed, 0 failed, 89 skipped**.
- **Playtest** (rotation round):

| Moment | Slot 1 (Ink AK) | Slots 2-3 (Ink Pistol, Ink Grenade) |
|---|---|---|
| Spawned (`playtest_full.jpg`, `playtest_weapon_bar.png`) | White sketch | Faded grey |
| After a click on slot 2 | Faded | Slot 2 white |

## Roll back

Push `code/WeaponIcon.before.lua` and `code/HudScreens.spec.before.lua`. For GameplayScreen, set its three edits back
by hand:
- `ITEM_IDLE_*` → `SetTint(holder, WHITE, if isActive then 0 else 0.35)`;
- `WeaponIcon.Set(…, "Sketch")` → `WeaponIcon.Set(…)`.

Another session edits that file too, so don't push the old full file.

## Possible next steps (not asked)

- Dark key caps with white numbers, as in the reference (the HUD's caps are white everywhere today).
- A larger selected gun, as in the reference (today it is 1.1 × vs 0.94 ×).
