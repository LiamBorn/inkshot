# Equip frame: phone layout (helper B_phone, 2026-10-13)

Task: on phones (screen under 500 px tall, `LobbyScreen.Hud.PhoneHeight`) the frame was too small to tap and read.
Before: 57-59 px tiles, 7-9 px tile names, 11 px slot names, 29-30 px quick cards and BACK. Also folded in: the 3
EquipView bugs the spec helper found.

## What changed

| Instance | Change | Checksum |
|---|---|---|
| `StarterPlayerScripts.Client.Controllers.EquipController.EquipView` | phone layout + 3 fixes | 2844754937 → **930037630** |
| `StarterGui.UI.Drafts.EquipScreen` | 34 attributes only (no position, size, name or anchor changed) | — |

Files: `EquipView.before.lua` / `EquipView.after.lua` (= `../code/new/EquipView.lua`), `template_touch.lua` (sets
the attributes; `touch(true)` removes them), `probe.lua` (layout probe), `check_fixes.lua` (checks the 3 fixes + a resize).

### EquipView
- `EquipView.PhoneHeight = 500`. At bind it collects every part with `TouchPosition` / `TouchSize` (UDim2) or
  `TouchHidden` (bool) attributes, the same idea as GameplayScreen's device layouts. The tile prototype's parts are
  collected by path, so each tile copy gets them too. `_layout(force)` applies the phone or desktop set. It runs at
  bind, on `gui.AbsoluteSize` changes, and at the top of every `Step`. The per-frame check is needed because no
  AbsoluteSize change signal fired in Edit mode, so the signal can't be relied on alone.
- `slotCentre(self, step)` / `tileCentre(self, k, n)` are phone-aware. Phones use the slots' BasePos and the Choices
  row's TouchPosition / TouchSize / `TouchSpacing`. Desktop uses the same formulas and numbers as before (`DESK_GRID`).
  Tiles are placed by `placeTile`, which a resize also re-runs on live tiles, and the outline follows.
- Effects scale with the phone sizes: the landing ring, droplets, the flyer and the "ONLY ONE OWNED" tag
  (`SlotScale` / `TileScale` are exactly 1 on desktop).
- Phones only: `TouchHidden` parts (the Description line) stay hidden. The quick cards' hover lift uses the panel's
  phone height.
- `Inspect()` has `Phone`. The rest of the public API is unchanged.

### Fixes from the spec helper
1. A Close from READY brought the Outline back for about 0.22 s. Close now keeps an existing `Leave` (parts, slots and
   cards). Step hides a dried Outline using its own Leave's time scale. Open in a non-Pick phase marks the Outline as
   already dried.
2. Close didn't cancel timers. `table.clear(self.Timers)` now runs in Close and Destroy, and every timer body
   (landing, skip tag, next row, READY and its per-slot stagger) returns at once when the frame isn't open.
3. The quick flip shrank the slot to a dot. `Anim.BaseSize` is now stored. While flipping, the root's width is squeezed
   from BaseSize (the uniform UIScale stays for the other effects), and the size is restored when the flip ends.
   The phone layout writes BaseSize, so a flip on a phone squeezes the phone size.
- The unused `self.Closing` is removed.

### Phone layout (design px on the 1920x1080 board)
- **Top row (y 30):** Header 620x54 at x 760, then Category 680x54 at x 1430. The Description line is hidden.
- **Slots:** 166 (x1.3), y 200, 250 apart, centred on x 1110. Each name box is 1.45 x 0.28 of its slot.
- **Tiles:** 213 (x1.3), y 484, 270 apart (`Choices` 1400x230 at (1110, 484), `TouchSpacing` 270). Each name box is
  260x47, wider than its tile, so "Ink Burst Rifle" fits.
- **Quick loadouts:** a 350x850 column at (205, 485). Cards are 350x155. Each card's check gets a square TouchSize.
- **Join buttons:** SPAWN moves to (1110, 830), under the tiles. BACK is 460x128 at (250, 1000).

Why a top row: the live game has Roblox's top bar, and `Common.fitScreenTopbar` shrinks the whole board below it on
every device, because the 16:9 board always reaches y 0. On an 844x390 phone that leaves 64..254 px above the death
card. The old order (header, slots, category, tiles) at x1.3 doesn't fit in that space. Putting the header and the
category side by side does: the hovered tiles end at design ~601, while the death card's drawn top is at ~625 with a
58 px bar and 703 without one.

## Probe (Edit mode, no capture)
How it runs: a non-Archivable `EquipProbe` ScreenGui goes in StarterGui (Enabled, DisplayOrder -10). An offset Frame
at x 6000 holds a copy of `Drafts.EquipScreen.Screen` bound by the live EquipView, plus a copy of
`SplattedScreen.Screen` for the death card at rest. The probe opens the frame (Respawn, then Join), steps it 3 s and
measures. Then everything is destroyed.

The "death" column is the drawn top of the SplatCard (pill, jelly or text), not its holder boxes.

`inset58` runs `Common.fitTopbar` with a 58 px bar on the copy, the way the live client does it. Edit mode reports
`GetGuiInset() = 0`, so the plain rows have no top bar.

Phone tap targets cover tiles, slots, cards, SPAWN and BACK. Tiles are checked hovered (x1.1 + 6 px lift) against the
quick loadouts, slot names, category and slots. Other pairs checked: header / category / captions / outline, and the
join buttons.

### Before (EquipView 2844754937, no attributes)
| size | tile px | tile name | slot px | slot name | card | min tap | frame bottom / death top | issues |
|---|---|---|---|---|---|---|---|---|
| 667x375 | 56.9 | 8 | 44.4 | 11 | 29.2 | 28.8 | 241 / 244 | names, taps |
| 844x390 | 59.2 | 9 | 46.2 | 11 | 30.3 | 30.0 | 251 / 254 | names, taps |
| 1024x768 | 87.5 | 13 | 68.3 | 17 | 44.8 | 44.3 | 466 / 524 | OK |
| 1280x720 | 109.3 | 17 | 85.3 | 21 | 56.0 | 55.3 | 463 / 469 | OK |
| 1920x1080 | 164 | 26 | 128 | 32 | 84 | 83 | 694 / 703 | OK |
| 2560x1080 | 164 | 26 | 128 | 32 | 84 | 83 | 694 / 703 | OK |
| 3840x2160 | 328 | 52 | 256 | 64 | 168 | 166 | 1388 / 1406 | OK |
| 667x375 inset58 | 47.2 | 7 | 36.9 | 9 | 24.2 | 23.9 | 264 / 244 | **covers the death card** |
| 844x390 inset58 | 49.5 | 7 | 38.6 | 9 | 25.4 | 25.1 | 274 / 254 | **covers the death card** |

### After (EquipView 930037630 + the template's attributes)
| size | tile px | tile name | slot px | slot name | card | min tap | frame bottom / death top | Description | issues |
|---|---|---|---|---|---|---|---|---|---|
| 667x375 | 74.0 | 15 | 57.6 | 16 | 53.9 (name 10) | 44.2 (BACK) | 209 / 244 | hidden | OK |
| 844x390 | 76.9 | 16 | 59.9 | 16 | 56.1 (name 10) | 46.0 (BACK) | 217 / 254 | hidden | OK |
| 1024x768 … 3840x2160 | unchanged | | | | | | | shown | OK |
| 667x375 inset58 | 61.3 | 12 | 47.8 | 13 | 44.7 | 36.6 (BACK) | 237 / 244 | hidden | names < 14, BACK < 44 |
| 844x390 inset58 | 64.3 | 13 | 50.1 | 14 | 46.9 | 38.4 (BACK) | 245 / 254 | hidden | tile name 13, BACK < 44 |

In the no-bar probe, the phones show nothing off-screen and no overlaps, and no tile meets the quick loadouts.
Tiles are x1.30 and slots x1.30. Names are 15-16 px. Every tap target is 44 px or more. The frame ends 35-37 px above
the death card. Desktop sizes are identical to the before rows.

`check_fixes.lua` on the live module: all 12 checks pass. That covers the 3 fixes and a 1920x1080 → 844x390 → 1920x1080
resize while picking: tiles 76 px, the outline on slot 1, the Description hidden, then all sizes back. On the old
module the 3 bug checks fail as reported.

Specs: `Filter "Equip/"` gives 28 passed, 0 failed, 0 skipped (EquipCore 17 + EquipView.spec 11, spec checksum
3402045858).

## Risks / notes
- **The real top bar.** With Roblox's 58 px bar (live client), the whole board shrinks on every device. Phones then
  get 12-14 px names (still above the death card). BACK is 37-38 px, and UiFx's MinTouchSize hit area makes it 44 px on
  touch.
- **Desktop with the top bar, not changed here (desktop had to stay as it was).** At 1920x1080 the hovered tiles end
  at 717 px against the death card's 703, and unhovered at about 709. At 1280x720 it's 486 against 469. So on a desktop
  with the top bar, the choice row overlaps the top of the death card by 6-17 px. The before probe shows the same, so
  this predates the phone work. A fix would be a desktop layout change, for example Choices / tiles about 20 design px
  higher, or passing tops so only the header moves down.
- iPhone safe insets (DeviceSafeInsets on EquipScreen, 47 px notch sides, 21 px home bar) shrink the board further.
  They weren't probed.
- The quick cards' names stay at about 10 px on phones. "Ink Burst Rifle" on a card is width-limited. Widening the
  name would run into the SAVED tag.
- The header label is about 11 px on phones, the same as before.
- The template's ChangeHistory recording returned nil from execute_luau, as seen before. The attributes are set, but
  there's no undo step. To roll back, run `template_touch.lua` with `remove = true`, or push `EquipView.before.lua`.
  The view runs fine without the attributes: it falls back to the desktop layout.
