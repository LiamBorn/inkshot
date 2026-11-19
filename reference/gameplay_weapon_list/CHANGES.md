# Gun list on the plate (WIP place, 2026-10-08)

A follow-up to `../gameplay_polishing20_live/CHANGES.md`. That change put only the gun in hand on the dark plate.

## The request

> Do these things on the last task to the guns list within the gameplay
> 1. Change the color of the selected weapon
> 2. Make sure to show all the guns like how it was previously
>
> See image listed above on how to set it up

`reference_weapon_list.png` is the user's image. It shows guns stacked on the right, each with its key number beside
it, and the selected one with a dark band behind it and its name underneath ("Desert Eagle | Racer8").

**The user's answers:**
- The selected gun stays **white**; the others are faded.
- The name line shows the **gun name only**. Skins don't render in matches yet.

## What the player sees (PC / console)

`WeaponPanel` is now a list of every gun, 320 × 318 at (1564, 657). Its right edge is on the key bar's, and it sits
14 px above the bar.

| | Gun in hand | Other guns |
|---|---|---|
| Sketch | white, full size | faded, as the old weapon bar's idle slots: grey (150, 150, 162) at 35 %, 0.85 × size |
| Dark plate (the design's frame) | behind it | none |
| Name (FredokaOne) | underneath, e.g. "Ink Pistol" | none |
| Key | "1" / "2" / "3" on the right, white with a dark outline | same |

**Switching guns:**
- the plate slides to the new gun (Quint, 0.2 s);
- the new gun grows to full size and the old one shrinks (Back, 0.22 s);
- the name pops (0.8 → 1).

Reduced motion jumps straight to the end state.

**Other cases:**
- **Pad:** the keys show KeyHints `Slot1`-`Slot3` for the pad; a slot without a pad key shows none.
- **Empty slot:** it is left out.
- **Touch:** unchanged: no list, the tappable slot row at the bottom centre.
- **Map open (PC):** the list stays; the Grenade / Leaderboard bar steps aside.

## Template (`make_list.lua`)

The script builds the new panel and swaps it in. The single-gun panel is kept as
`StarterGui.UI.Drafts.Backups.WeaponPanel_Single`.

```
WeaponPanel     320 x 318 (aspect constraint), DX/DY/DW/DH + Note
  Highlight     320 x 102, moved to the slot in hand
    Plate       the design's dark plate (102 x 320 picture, -90°)
    GunName     Shadow + Text, FredokaOne, at (0.55, 0.83)
  Slot1-3       320 x 102, 6 px apart
    Gun         (0.55, 0.4), 0.62 x 0.62: the sketch goes here
    Key         (0.93, 0.4), 0.09 x 0.30: "1" / "2" / "3"
```

Every GuiObject is centre-anchored. The slot boxes, the Gun / Key / GunName boxes and the spacing can all be edited
in Studio.

## Code

| Script | Before | After |
|---|---|---|
| `MatchHud.Screens.GameplayScreen` | 776056732 | 1853056544 |
| `Tests/Hud/HudScreens.spec` | 982137980 | 2528646201 |
| `Tests/Hud/HudPolish.spec` | 1695422618 | 2348626889 |

The `code/` folder holds `received/`, `*.before.lua`, `*.patch`, `patch_list.py` / `patch_specs_list.py`, and
`push.lua` with `checksums.json`.

**`GameplayScreen`:**
- **New `PanelSlot` type** (Frame, Gun, Key, Scale, WeaponKey, StateKey). New fields: `_panelSlots`,
  `_panelHighlight`, `_panelWeapon`, `_panelActive`. `_panelGun` is gone.
- **`_stepPanel`:**
  - every slot's gun goes through `WeaponIcon.Set(…, "Sketch")`;
  - the tint is white / 0 in hand, else `ITEM_IDLE_COLOR` / `ITEM_IDLE_TRANSPARENCY`;
  - each slot's `SlotScale` UIScale on Gun: 1 in hand, `PANEL_IDLE_SCALE` 0.85 otherwise;
  - a slot without a gun is hidden;
  - the plate (Highlight) tweens to the slot in hand and the name follows it.
- **`_stepDevice`** writes each slot's Key from `KeyHints.text("Slot" .. n, device)`, hidden when "".
- **`Inspect().Panel`** gains `Slots`, `Active` and `Keys`.

**Specs:**
- **HudScreens:**
  - the plate test was rewritten for the list: Slots / Keys / Active, the plate on slot 2, the white in-hand gun vs
    faded smaller others, switching slides the plate and swaps the looks, map / touch / pad, an empty slot hidden;
  - the feed-pill test's slide check now uses a TweenService drawing probe. The Monetization session reported that it
    failed while Studio wasn't drawing.
- **HudPolish:** the layout test checks the list:
  - 320 wide, right edge at 1884;
  - Highlight 320 × 102;
  - three stacked 102 px slots, each key right of its gun;
  - the bar under it, right ends together.

## Verified

- **Layout:** `probe_list.lua` ran at 11 sizes: no overlaps, nothing off-screen. At 1080p:
  - list (1564, 657)..(1884, 975);
  - slot 1 gun (1641, 666)..(1839, 729), key (1847, 683)..(1876, 713);
  - bar (1384, 989)..(1883, 1039).
- **Preview:** `studio_preview.jpg` (slot 2 in hand: Ink Pistol on the plate, Ink AK and Ink Grenade faded).
- **Tests** (Studio drawing):
  - Hud: 168 passed, 0 failed, 3 skipped;
  - full suite: 3438 passed, 0 failed, 89 skipped.

## Roll back

- **Template:** move `Drafts.Backups.WeaponPanel_Single` back as `GameplayHUDScreen.Screen.WeaponPanel`, replacing the
  list.
- **Code:** push `code/*.before.lua`, but only if the checksums still match the "After" column. Otherwise revert the
  hunks in `code/*.patch` by hand.
- **Playtest** (rotation Capture the Flag with bots; no console errors), screenshot `playtest_list.jpg`:
  - **Deployed:** Ink AK was in hand (white, scale 1, plate on slot 1, "Ink AK"); Ink Pistol and Ink Grenade were
    faded (0.35, scale 0.85).
  - **After WeaponController DevBridge `Slot 2`,** logged every frame: the plate slid 0.160 → 0.452 → 0.500
    (slot 2's centre) in ~0.2 s. Slot 1 shrank 1 → 0.85 and slot 2 grew 0.85 → 1.01 → 1.00. The name became
    "Ink Pistol".
  - **Feed:** a full 5-pill feed cleared Settings K.
