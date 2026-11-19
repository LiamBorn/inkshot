# GameplayShowcase import (Figma 1785:38), 2026-11-09

> "Look "GameplayShowcase" and reimport & implement 1. Weapon Cards 2. Key Hints 3. Announcement/Notification 4. Server Status ..."

**Where:** `StarterGui.UI.Drafts.GameplayShowcaseScreen_Import` (WIP, `Enabled = false`): the faithful import. The live match HUD wears this design
through its own template (`reference/gameplay_showcase/build/CHANGES.md`).

**Node:** Splatoon UI `6bTQxv11dp3IMSu63qjgwm` > InkShot > group **GameplayShowcase** `1785:38` (1920 x 1080 at 133, 15904; this was "Weapons Frame & Settings" on
11-07, the user renamed and extended it). Imported: `Weapon Cards` 1905:136 + `Rarities` 1791:706 (section GunSlots), page-level `Key Hints` 1785:452 (KeyBar),
`Announcement/notication` 1874:392 (Announce), `Server Status` 1903:156 (ServerStatus). The rest of the frame (mock screenshot, map, timer, points, kill feed, crosshair,
XP feed, abilities, kill counter) was left out: not asked for and already live. The tier sheet is `Weapon Selectors · Rarities` 1898:162 (the corner tints).

## Built tree (82 plan parts; Frame 23, ImageButton 5, ImageLabel 42, TextLabel 22)
- `Announce` (rotated -4.24°): `Panel`, `SplatLeft`, `SplatRight`, `Label` ("DOUBLE SPLAT", FredokaOne 63.5, 5 px black outline).
- `ServerStatus`: `Region`, `Pin`, `Ping`, `FPS`, `Version` (Montserrat ExtraBold).
- `GunSlots`: `Slot1` (Common), `Slot2` (Rare), `Slot3` (held, Legendary), each `Back`, `Main`, `Shade`, `Texture`, `Badge` (`Plate` + `Key`), `CornerAccent` (`Band`, `Triangle`), `Sparkle1-4`; `WeaponName` (five tier states).
- `KeyBar`: `SettingsBtn`, `LobbyBtn`.

## Pictures
`uploads.json` (41 ids): R1..R42 (the sheet, 8 reused from the 11-07 import where identical) + the **Kit** for runtime tinting and motion (`kit_cut/`):
`Panel` / `Panel1000` (the band, white, unrotated; Panel1000 = 1000 x 138 so ImageRects are exact: rbxassetid://112696701345644), `SplatLeft`, `SplatRight` (white, in the band's untilted frame),
`TexSqB`, `TexHdB`, `TexSqShadeB`, `TexHdShadeB` (the card overlays with their alpha x4, shown at ImageTransparency 0.75 so they can flash), `Sparkle` (a soft dot).

## Pipeline (no HTTP into Studio: the allowlist block still holds)
`make_params.py` -> planner (sheet + `--store`), `plan_hash.py` MATCH 6698 / 1483767, `download_assets` x3, `prepare.py` (42 -> 33), uploads in batches of 4-6 through a local server, `gen_build.py` -> `build_min.lua` pasted inline.

## Checks (Edit)
11 sizes (iPhone SE ... 4K): nothing off screen, no new overlaps (the design's own: the held card's Back / Main touch the Lobby key letter's box), max section error vs Figma 0.00 px, 17 labels none squeezed, every ImageLabel has its image. The TEMP page was deleted; the group's bounds were unchanged.
