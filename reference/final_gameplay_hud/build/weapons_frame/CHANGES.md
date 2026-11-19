# Weapons Frame & Settings re-skin: LIVE in WIP (2026-11-07)

> "Now change the current Weapon Frames, Names of the Weapons, Bottom information to match the new design (See Image)
> 1. Import the "Weapons Frame & Settings" from figma into studio 2. Make sure all the animations, tweens, and effects
> that are shown for these stay the same (Your just replacing them with the new design 3. The Bottom information
> consisting of "Settings, and Lobby" make sure to add the other information that is shown within the gameplay and keep
> the same layout, but using the new design 4. When importing make sure everything is scaled correctly for Console,
> Mobile, and PC 5. Make sure to match the same size that these were before the replacement and scale up or down these
> frames if needed to match the previous design. If im missing any information please do it, this is going to be for
> the gameplay" (the user, relayed by the lead session; the image wasn't attached: the frame was found by name, one match)

Build files (scripts, code copies, specs, captures) live in `reference/weapons_frame_settings/build/` (the code headers
point there); the import record is `reference/weapons_frame_settings_figma_export/README.md`.

## What's live

`StarterGui.UI.GameplayHUDScreen` is now **Version FinalV3** (Design Final, Layout GameplayHUDNew): a copy of the FinalV2
template taken at build time (every live switch kept) with three things re-skinned to Figma 1785:38. The FinalV2 template
is parked as **`Drafts.GameplayHUDScreen_FinalV2`** (the rollback).

| Part | New look | Switch (only FinalV3 has it) |
|---|---|---|
| `GunSlots.Slot1-3` | each card: `Square.Face` = Back (the tier's darker ring) + MainShadow + Main (the tier colour) + Shade (dark to the bottom) + Texture (halftone); `Held` = the same plus the white Outline, on the Figma's skewed held shape; `Badge` = a black plate inside the top-right corner with the key in white | GunSlots `CardLook = "Frames"` |
| `GunSlots.WeaponName` | each tier state's glow `Bar` (a thin blurred tier strip) and its words' gradient (Figma colours: e.g. Legendary #F58F01 > #C58C3C > #F58F01) spread across the words | WeaponName `GradientFit = true` (each gradient's authored keys in its `FitBase` attribute) |
| `KeyBar` | four dark pills in the live order **K Settings, TAB Leaderboard, G Grenade, L Lobby**: the big outlined key letter over the pill's left end, the label after it | KeyBar `HintLook = "Pills"` |

Sizes and spots (requirement 5): measured live on 2026-11-07 and kept.
- Cards: the binder's 115 px idle / 144 px held on the same spring, right edge x 1883 and bottom y 1016 (live at a 640 px
  tall window: 68 / 85 px, as before). The Figma's 110 / 120 px cards are scaled to them.
- Name: the same box and text size. The old and new Figma names are both a 172 x 29 box with 23.7 px text; only the colours
  and the glow differ.
- Key row: the **old KeyBar box exactly** (601.3 x 31 design px, right edge x 1883, centre line y 1044.5). Each pill is 31 px
  tall (the Figma's 26 px x31/26) and 143 px wide (the Figma's 120 px pill), wider when its words need it (Leaderboard with TAB:
  218 px). The four run x 1179 to 1883, past the old box's left edge (nothing there; nothing clips). On a pad Settings shows
  MENU and widens to 215 px.

Motion kept (requirement 2). The binders are unchanged in behaviour; only paint and placement read the switches.
- Cards W1-W9: the landing rise and pop, the 144/115 spring, the 0.12 s face cross-fade with the held face unfolding from
  x0.92, the gun hop and dip, the selection shine, the Epic/Legendary sheen, the refusal shake and red flash (now Main's
  silhouette in red, and the badge plate flashing from its black), the reload fill, the flip, the respawn re-land, the
  d-pad badges, touch centring.
  - The reload fill runs as a white strip near the held card's bottom: Main's own shape, rows 197-212 of its picture.
    The new design has no band to fill.
- Name: the drop-and-fade and stamp on a switch, the glow sweep, the landing stamp (all in Cards / showName).
- Key hints H1-H6: the rise in from the right, the held-key brighten and dip (HudKeycaps sinks the letter 2.5 px), the
  K / L / G pops, the refused shake and red flash, and the pad flip. On a pad Leaderboard / Lobby fold away and Settings /
  Grenade slide right.
  - The flash now fills the pill (`Pill.Flash`).
  - G's refill: a white copy of the letter (`LightClip.Light.KeyDark`) rises over a grey one while the grenade recharges.
  - Pill widths follow the device flip and any key rebinding (the row is laid out from the measured words:
    `Trythis.pillRow`).

Devices (requirement 4): the parts sit inside the old aspect-locked sections, so they scale exactly as the old ones did.
Checked live on PC, gamepad (MENU / B pills slide right, the d-pad badges) and touch (cards at the bottom-centre touch spot,
no key row, no name, no badges, as before). The import's 11-size probe gave 0 overlaps and 0.00 px.

## Code (pushed by exact `multi_edit` hunks; HTTP into Studio is still blocked)

| Script | before | after |
|---|---|---|
| `MatchHud.Screens.GameplayHUDNew.Cards` | 48273 / 2471435761 | 52008 / 2478167560 |
| `MatchHud.Screens.GameplayHUDNew.Trythis` | 32267 / 3206988191 | 40888 / 977541910 |
| `MatchHud.Screens.GameplayHUDNew` | 57312 / 2706197091 | 59541 / 2595525958 |
| `Tests.Hud.WeaponsFrameSettings.spec` (new) | none | 22847 / 1823032240 |
| `Tests.Hud.GameplayHUDCards.spec` | 89213 / 3463873989 | 89869 / 1190911034 |
| `Tests.Hud.FinalHud.spec` | 28616 / 2511184764 | 28849 / 989576775 |

- **Cards:** `Cards.Frames` (tier Back / Main colours, badge boxes), `Cards.lookOf`; a Frames paint branch; the badge
  inside the corner, sized with the card; the badge flash from its own colour (`GlossRest`); `Inspect().Look`.
- **Trythis:** `Trythis.Pills`, `pillRow`, `textWidth`; `_layoutPills` at bind and on a key-word change; `posePill` each
  frame (width follows the device flip); `Pill.Flash`; `Inspect().HintLook` / `Keys[*].W`.
- **GameplayHUDNew:** `fitKeys` + `fitGradient` in `showName`, only with `GradientFit`.
- **Specs:** the new `Hud/WeaponsFrameSettings` (11 cases) covers the template, the cards on it, the pills, `fitKeys` and the
  classic template still binding the classic look. `GameplayHUDCards` now tests the classic cards on the parked FinalV2
  once the live cards say Frames. `FinalHud` accepts Version FinalV3.

Template scripts (run in Edit): `template_frames.lua` (15702 / 3483240538) built `Drafts.GameplayHUDScreen_Frames`, then
`swap.lua` (1744 / 3316649734) made it live, then `template_fix1.lua` (4282 / 823994174) re-laid the KeyBar into the old box
and stored `FitBase`. A rebuild from scratch = template_frames + template_fix1.

## Tests

| Filter | before (16:11Z) | after (17:08Z) |
|---|---|---|
| Hud/ | 610 / 0 / 3 | **621 / 0 / 3** |
| CrossPlatform/ | 92 / 0 / 1 | 92 / 0 / 1 |
| UIKit/ | 140 / 1 / 1 (UiFx Button tween timing: Studio wasn't drawing, Mac locked) | 141 / 0 / 1 |
| InputCamera/ | 223 / 0 / 0 | 223 / 0 / 0 |

## Live playtests (TDM vs bots on Tidewater, Studio trip, Role Match)

1. 16:38-16:50Z: bound FinalV3, slots 1 > 2 > 3 > 1 switched the held card (68 > 85 px) and the name (Ink Sniper Epic,
   Ink Pistol Common, Ink RPG Legendary). The pad and touch layouts were right, 0 errors. Two bugs found and fixed
   (both below).
2. 17:00-17:06Z: after the fixes, the name gradient was stable (4 keys) and the row's right edge sat on the old one.
   Captures: slot 1 held, slot 3 held, gamepad, touch (`build/captures/`, sheet `live_sheet.jpg`). 0 HUD errors, no
   warnings from the touched modules, 0 server errors.
   - The G refill wasn't caught on screen: the capture lagged past the 8 s lock set on the record. The spec checks it
     frame by frame.

Found and fixed on the way:
- **Name gradient compounding:** the authored keys were kept in a weak table keyed by the UIGradient. Roblox collects an
  Instance's Lua wrapper, the entry vanished, and each frame re-squeezed its own output: 9 keys, the middle colour at
  0.9999, the name all one colour. They now live in the gradient's `FitBase` attribute.
- **Key row on wide windows:** a 720 px KeyBar box (my first layout) aspect-fits around its centre, so on screens wider
  than 16:9 its right edge landed ~10 px left of the old row's (1375 vs 1385 px at 1464 x 640). The KeyBar now keeps the
  old box; the buttons are their pills' boxes.

Side effects: two Studio test-profile TDM rounds (XP / coins on the Studio profile only).

## Rollback

Run `reference/weapons_frame_settings/build/rollback.lua` (1774 / 1409585079) in Edit. It swaps
`Drafts.GameplayHUDScreen_FinalV2` back live and parks FinalV3 as `Drafts.GameplayHUDScreen_Frames`. No code change is
needed: without the switches every binder draws the classic look, and the Hud/WeaponsFrameSettings "classic" case keeps
that tested. `swap.lua` redoes it.

## Not done / open

- Not published: the live game gets it with the next publish (the user's).
- The memory-heavy Studio (7.2 GB, swap 10.3 / 11.2 GB at 16:58Z) made the second playtest's first boot time out. A ⌘Q +
  reopen before the next long session would help.
- Touch: the held card sits just above the screen's bottom edge, over the Version label. Same spot and size as before
  (pre-existing O1 in the polish device check).
