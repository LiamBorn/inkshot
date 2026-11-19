# GameplayPolishing2.0 goes live in the match HUD (WIP place, 2026-10-08)

## The request

> Now make Gameplaypolishing2.0 live but do these things
> 1. Replace the current kill feed with the one in "Gameplaypolishing2.0" (Make sure to use the current gun icons in
>    the gameplay)
> 2. Whenever a gun is selected/being used in the gameplay use the transparent frame right above the "Leaderboard
>    Tab" (Make sure to also use the current font within the game and put underneath the gun the name of the gun)
> 3. Finally the "Quick Melee" & "Leaderboard" with the frame this will be set up exactly as how it shows in the
>    image (Make sure its aligned with the guns right above it)

**The user's answers:**
- The current-gun plate **replaces** the right-hand 1/2/3 weapon column on PC / console. Keys 1/2/3 still switch
  guns, and touch keeps its tappable slot row.
- The bar is exactly the design, but **"Quick Melee F" becomes "Grenade G"** (the grenade key).

The source is Figma "Splatoon UI" › Gameplay HUD › GameplayPolishing2.0 (578:413), imported earlier to
`StarterGui.UI.Drafts.GameplayPolishing20Screen` (see `../gameplay_polishing20_export/README.md`). `figma_578_413.png`
is the frame's render.

## What the player sees (PC / console)

| Part | Where (1080p design px) | What it shows |
|---|---|---|
| **Kill feed** (`KillFeed`) | pills 380 × 48 from (1508, 206), 8 px apart, up to 5 | the design's dark pill: killer, the gun's white sketch, victim. Names are in their team inks (the victim no longer greyed). The three are centred as one group, as in the design. The viewer's own splats are outlined yellow, the others white at 50 %. Rows slide in from the right, newest on top. |
| **Gun in hand** (`WeaponPanel`) | the dark plate 320 × 102 at (1564, 722) | the active slot's gun as a white sketch (the weapon bar's icon style), with its name underneath in **FredokaOne** (the game's font). Both pop in (0.8 → 1, Back, 0.22 s) when the gun changes. |
| **Key bar** (`KeyBar`) | 499 × 50, right end at x 1883 (the plate's right edge is 1884) | "Grenade **G**" and "Leaderboard **TAB**". The key caps come from KeyHints per device: G / TAB on keyboard, the pad's grenade key / VIEW on a pad. |
| Settings K (`Controls`) | 144 px lower (502..548) | moved so a full 5-pill feed (down to y 478) never covers it |

**Hidden on PC / console:** the 1/2/3 weapon column (`Loadout`; the plate replaces it) and the old hint row
(`Actions`: "Reload R"; the key bar takes that corner).

**Map open (PC):** the key bar and Settings step aside. The plate stays, as the weapon column used to.

**Touch:** no plate, no key bar (touch has no keys). The tappable slot row stays at the bottom centre, as before.

**Long names:** a name box shrinks to its text, measured as drawn. When the two names don't fit beside the gun in 92 %
of the pill, the short one keeps its size and the long one takes the rest; its text scales down. If both are long,
they share the room equally.

## Template (`make_live.lua`)

The script builds on a copy of the live `GameplayHUDScreen` and swaps it in only when every step succeeded. It
couldn't be one undo step: another session held the plugin's ChangeHistory recording. The HUD as it was is now
`StarterGui.UI.Drafts.GameplayHUDScreen_PrePolishing2`.

- **`KillFeed`:** 380 × 104 (two pills and the gap), with an aspect constraint. `Kill1` is the draft's pill with its
  `Content` flattened into it:
  - Shine;
  - Killer (Montserrat Heavy Italic, right-aligned);
  - Weapon, 0.17 of the row wide (the gun's slot: guns are long);
  - Victim (left-aligned);
  - Outline.

  Kill1 carries `FeedStyle = "Polishing2"`. `Kill2` sits one pill + 8 px lower; it only gives the step. The old rows
  are in the backup.
- **`WeaponPanel`** (new) holds:
  - `Plate`: the draft's DarkPlate, its 102 × 320 picture turned −90°;
  - `Gun`: an empty Frame at (0.6, 0.4), size 0.5 × 0.62 of the plate;
  - `GunName`: a Shadow + Text label in FredokaOne at (0.6, 0.83).
- **`KeyBar`** is the draft's `BottomBar`:
  - `MeleeShortcut` → `GrenadeShortcut` with `QuickMeleeKey` → `GrenadeKey`, the label reading "Grenade" and the key
    "G";
  - "Grenade" is 0.697 × the width of "Quick Melee", so its label box shrank by as much (54.8 px). The bar's left end
    moved in by the same amount, keeping the design's padding; the right end stays on the plate's.
- **`Controls`:** +144 px (DY attribute too).
- **`Actions`:** `Visible = false`, with a note. It is kept because `InkWarning` copies `Actions.ReloadKey.Keycap`
  for the LOW INK message.
- **Attributes:** every new part has DX / DY / DW / DH and a Note, and the screen's FigmaNode names 578:413.
- **Anchors:** every GuiObject in the feed, plate and bar is anchored 0.5, 0.5.
- **Editable in Studio:** the plate's Gun / GunName boxes, the feed's Weapon slot width (its X scale) and the bar's
  labels.

## Code

| Script | Before | After |
|---|---|---|
| `MatchHud.Screens.GameplayScreen` | 1970520087 | 776056732 |
| `Tests/Hud/HudScreens.spec` | 63816023 | 982137980 |
| `Tests/Hud/HudPolish.spec` | 2182669139 | 1695422618 |

The `code/` folder holds `received/` (pulled from Studio), `*.before.lua`, `*.patch`, `patch_live.py` /
`patch_specs.py` (they rebuild the new files from `received/`), and `push.lua` with `checksums.json`. The push is
checksum-guarded and compile-checked.

**`GameplayScreen`:**
- **Feed rows:**
  - `buildFeedRow` keeps a pill's authored slots: the old rows' repositioning only runs without FeedStyle.
  - `drawRow`: on a pill, the victim is in full team ink, the gun is `WeaponIcon.Set(…, "Sketch")`, and the outline
    for others is 0.5.
  - New pure `GameplayScreen.feedGroup(killerW, victimW, weaponW) -> (left, killerW, victimW)`.
  - New `fitRow(row)`: it measures each name's `TextBounds` with its box at the widest, then lays out
    killer | gun | victim centred. When the text isn't measurable yet (not on screen), it restores the boxes and tries
    again next frame.
  - New `_fitFeed()` runs every frame and refits a pill when a name or the row's pixel size changed.
  - `_layoutFeed` stacks rows from the template row's own position (`_rowHome`, centre-anchored) instead of (0, 0).
- **Gun in hand:** new `_stepPanel(entry)` runs after `_stepItems`. It draws the active slot's weapon
  (`slotWeapon(entry, ActiveSlot)`) as a sketch and sets its name (`Catalog.weapon(id).Name`). On a change it pops
  the `PanelPop` UIScale on Gun and GunName (not under reduced motion).
- **Visibility:** new `_showParts()` (used by `_stepDevice` and `SetMapOpen`).
  - Controls: `not touch and not mapOpen`.
  - Actions: the same, but only when there is no KeyBar.
  - KeyBar: `not touch and not mapOpen`.
  - WeaponPanel: `not touch`.
  - Loadout: `touch and not mapOpen` when a plate exists, else the old rule.
  - Older templates without the new parts behave as before.
- **Key caps:** `_stepDevice` writes `KeyBar.GrenadeShortcut.GrenadeKey` = KeyHints `SubWeapon` and
  `KeyBar.LeaderboardShortcut.LeaderboardKey` = KeyHints `Scoreboard`.
- **`Inspect`:**
  - new `Panel {Weapon, Name, Shown}` and `LoadoutShown`;
  - Hints include the two key-bar caps;
  - a hint counts as shown only when every frame up to the screen root is visible.

**Specs:**
- `HudScreens`: the hints test now expects Reload hidden and Grenade G / Leaderboard TAB. Three new tests:
  - **feed pills:** team inks, the yellow own-splat outline, the sketch view, killer | gun | victim order, rows
    stacking from the template row;
  - **`feedGroup`:** centring, long names sharing the room;
  - **the plate:** InkPistol → InkAK with the name and pop, FredokaOne; map open hides the bar but keeps the plate;
    touch shows the slot row; pad keys.
- `HudPolish` layout test:
  - the plate is 320 × 102 at x 1564;
  - the bar's right end is on the plate's;
  - Actions is hidden but its key cap is kept;
  - a 5-pill feed clears Settings and the plate;
  - the new parts are in the overlap and anchor checks.

## Verified

- **Layout:** `probe_live.lua` ran at 11 sizes (iPhone SE … 4K) with the PC state and a 5-pill feed: no overlaps and
  nothing off-screen. Rects at 1080p:
  - pill 1 at (1508, 206)..(1888, 254), pill 5 ends at y 478;
  - plate (1564, 722)..(1884, 824);
  - bar (1384, 989)..(1883, 1039);
  - Settings (1718, 502)..(1886, 548).
- **Preview:** `preview_live.lua` produced `studio_preview.jpg`: three splats (one the viewer's), "Ink AK" on the
  plate, "Grenade G | Leaderboard TAB".
- **Tests:**
  - Hud: 168 passed, 0 failed, 3 skipped.
  - Full suite: 3316 passed, 1 failed, 89 skipped. The failure is `UIKit/UiFxOoze` (a timed hover animation in
    UiFx, untouched here); it passed alone (10/10).
- **Playtest** (rotation TDM on Tidewater with bots, deployed from the lobby; no console errors):

| Screenshot | What it shows |
|---|---|
| `playtest_pc_inkak.jpg` | Real bot splats in the pills, with sniper and AK sketches and names in the orange / blue team inks. The plate shows the Ink AK sketch and "Ink AK". Grenade G / Leaderboard TAB under it, Settings K clear of the feed, no slot column. |
| `playtest_pc_inkpistol.jpg` | After WeaponController DevBridge `Slot 2`, the plate shows "Ink Pistol". Logged every frame, the pop went 0.98 → 1.02 → 1.00. The feed shows "The sea [skull] PriyaWolf216" beside a gun splat. |
| `playtest_touch.jpg` | `UIController.DevBridge Device "Touch"`: no plate or bar, the tappable slot row at the bottom centre. |
| `playtest_map_open.jpg` | M held (PC): the plate stays, the bar and Settings step aside, and the map's key bar clears the plate. |

The playtest wrote to the Studio test profile (an autosave), never to live profiles.

## Notes for the user

- **"Leaderboard TAB" is a hint only.** In this game Tab (and M) hold the stage map; there's no separate leaderboard
  screen. The cap reads KeyHints `Scoreboard` (TAB on keyboard, VIEW on a pad, where VIEW also holds the map).
- **The Reload R hint is gone on PC.** The new bar takes its corner. Its row is still in the template (hidden), so it
  can come back elsewhere, for example under Settings K.
- **Gun icons** in the feed and on the plate use the weapon bar's white sketch style. Without `"Sketch"` in
  `drawRow` / `_stepPanel`, they'd show the full-colour model render instead.

## Roll back

- **Template:** in StarterGui.UI, rename `GameplayHUDScreen` (e.g. to `…_Polishing2`) and move it to Drafts. Then
  move `Drafts.GameplayHUDScreen_PrePolishing2` back as `GameplayHUDScreen`. The code handles both templates.
- **Code:** push `code/*.before.lua` only if nobody edited the scripts since (check the checksums). Otherwise revert
  the hunks in `code/*.patch` by hand.
