# FinalWeapons, updated Figma frame (2026-11-10)

The user: "Reimplement & import the "FinalWeapons" frame" (screenshot of the updated Figma group 1639:2455). Standing rules from 11-08: scaled for
Mobile, Console and PC; keep every effect, animation and tween, only the UI changes. Nothing published.

## What changed in your Figma (read 2026-11-10) and what's in the game now

| Figma | In the game (UI.WeaponsScreen.Final) |
|---|---|
| Every card shows its name (white; grey #928F86 on a locked card; the Selected card's name tilts with the card) | A `Name` label on every card (the binder fills it: the item's short name, or where a locked skin drops). The lock's own name line is gone. The name tilts 5.85 degrees with the Selected look (follows its M5 crossfade). |
| New card texture "Card Texture · Sunburst": sunburst + checker (10-13 %), a corner accent (band + triangle) in the rarity's light colour, 4 blurred sparkles; the halftone's fill is OFF | `Texture` / `SelTexture` now carry the sunburst picture (rest / tilted Selected, white art, tinted per rarity by `Model.accent`). No halftone. |
| Third column at x 472 (was 478); title at y 136 (was 144) | Same (Layout B.slots / B.title, the template). |
| Tabs at x 72 / 270 / 431 / 592; the open tab has two splats (Splat Left / Right) | Same; one pair of splats per tab (WFTabSplat*, WFTabSplatR*), both land / dry with the old ink motion, under all the tabs as before. |
| A yellow tilted price splat with a coin and "1,000" between the gun and the stats (page overlay "Favorite" 1911:240 + "[Icon]" 1919:252); the old dark "Coin Pill · Locked Guns Only" is hidden | BUY is that splat: shown on a locked gun only (as the pill was), one press buys, the press splat is yellow, "Not enough coins" sits under it. Coin and price tilted 15 degrees. |
| Buttons, stats, coins / gems, kills, name, gun, BACK | unchanged |

Phone / tablet: the price splat sits in the bottom row (where the pill went), 1.25 x the row's height; card names use the card's full width
and a name too long for one line at 14 pt goes on two. Console: the RB glyph moved right of ABILITY's new spot. All the old motion stays
(M1-M13, ink, sheen, the Legendary shine, press / hover).

## Art (build_v3/art)

`tools/render3.py`: Figma SVG exports (dl/) -> headless Chrome 2x -> final/*.png (white, tinted in game). Uploaded (uploads.json):
tex_rest 82475841409219, tex_sel 125290386777698, tab_splat_l 102652231551017, tab_splat_r 105186973415375, price_splat 136623382949972.
Boxes: boxes.json (card px / tab px / board px).

## Template

`template_v4.lua` -> `StarterGui.UI.Drafts.WeaponsScreen_V4` (a copy of the 11-08 live frame with the changes above).
`lead/swap.lua` ran 2026-11-10 (Final swapped, `FinalV3` = true on UI.WeaponsScreen). The 11-08 frame is parked as
`StarterGui.UI.Drafts.WeaponsScreen_FinalV2`.

## Code (pushed with exact-string edits; record: lead/code_edits.json)

| Script | Before (bytes / checksum) | After |
|---|---|---|
| Screens.WeaponsScreenFinal (names, texture accent tint, two tab splats + `tabInk`, yellow press splat) | 145767 / 3084571331 | 150318 / 692775009 |
| WeaponsMotion (Ink.TabSplats, C.Price) | 36892 / 10982863 | 37341 / 1180045459 |
| WeaponsFinalModel (Colors.*.Accent, Model.accent) | 22564 / 3272259862 | 23053 / 3074411955 |
| WeaponsFinalLayout (slots, title, tabs, glyph RB, toast, BuyBtn / Message, touch names + price splat) | 51678 / 551744585 | 52554 / 3647200382 |
| Tests.Lobby.WeaponsFinalLayout.spec (472 column; new: tabs + price splat spots) | 21568 / 3746629916 | 22084 / 1489193695 |
| Tests.Lobby.WeaponsScreenFinal.spec (template paths; new: names, accents, two tab splats, price splat) | 39605 / 3750393745 | 43392 / 3109674314 |

Second pass the same day (after comparing the Edit preview with your Figma): the names were ~30 % bigger than yours (the 11-08 lock line's
24 px box) -> 17 px (your 16.4 px Fredoka); the checker squares had faded because the whole texture was tinted -> the texture is untinted
and only its corner accent (child `Accent`) takes the rarity colour.

## Checks

- `Lobby/Weapons` 227 / 0 (after the second pass).
- `Lobby` 1003 / 4 / 1: the 4 = `LobbyDrips`, `LobbySpawnShine` x2 (need Studio drawing; the Mac's screen locked during the run) + my texture
  spec before its second-pass update (then `Lobby/Weapons` 227 / 0).
- Full suite (first pass, 21:54 UTC): 8,045 passed, 10 failed, 94 skipped. All 10 known: 8 need Studio drawing (Mac locked: HudScreens
  CombatText x2, LobbyDrips, LobbySpawnShine x2, UiFx Button x2, UiFxOoze), Maps/TidewaterPlaza TestingMap (since 10-18), Data/ItemRarity
  match HUD gradients. None from this work.
- Edit previews (first pass, the live binder on the draft): `captures/preview_pc_owned.jpg`, `preview_pc_locked_price.jpg` (the yellow
  splat on the locked Shotgun, "2,000"), `preview_console_locked.jpg` (RB beside ABILITY), `preview_phone_locked.jpg` (844 x 390: the
  splat in the bottom row), `preview_tablet_owned.jpg` (1024 x 768). The second pass isn't captured yet (Mac locked).
- Second-pass Edit previews (after the unlock): `captures/preview2_pc_owned.jpg`, `preview2_pc_locked_price.jpg`; the cards side by side
  with your Figma match (name size, checker squares, corner stripes).

## Live playtest (2026-11-10, 17:13-17:22 EST, Studio Play, test profile, PC; `.playtest_lock` held)

Passed: LOADOUT opens the updated frame (names on every card, the Selected card's name tilted -5.8, the new texture, PRIMARY with both
splats: `live_open_primary.jpg`); a tab switch moves both splats (SECONDARY: `live_secondary_tab.jpg`; the other tabs' splats off); a card
press selects it; EDIT -> the skins view (every skin card named, locked skins grey with where they drop, e.g. STREET PAINT CRATE:
`live_skins_view.jpg`); ALL GUNS back; UTILITY / ABILITY (Legendary RPG card, the Soon toast in its new spot above the bottom row:
`live_utility_tab_toast.jpg`); PREVIEW -> the Test Range (0.8 s) and Backspace back to the Weapons screen as it was, both splats re-landed
(`live_back_from_range.jpg`). Console: nothing from the Weapons screen; the new pictures loaded (no asset failures for them).

Not checked live: the yellow price splat (the test profile owns every gun; Edit previews + specs only), pad and touch (Edit previews +
specs). During the run something outside this test started a Quick Team Deathmatch search (GamemodesController's queue) right after the
first PREVIEW press, and the player was taken into a match; PREVIEW itself only opens the showroom (LobbyController `Preview` ->
`Showroom.tryOutBundle`), and the retry from the lobby opened the Test Range normally. Two interactive peer sessions were open (idle).

Known, not from this work: the console LB glyph sits on the white PRIMARY splat (white on white; it did on 11-08 too); the X glyph (EDIT)
stays on screen when EDIT is hidden on a locked gun.

## Rollback

`lead/rollback.lua` puts the 11-08 frame back (this round's code is inert on it: no SplatR, no Name parts, no TintByRarity textures, a BuyBtn
without a Splat). The code itself: apply lead/code_edits.json reversed (last edit first) and compare with the "before" checksums.
