# GameLoadout: the Loadout Select replaced (2026-11-08)

The user (2026-11-08, with a screenshot of Figma "GameLoadout"): "Now replace the current LoadoutSelect Plan with the new
one", keep every effect, tween and animation of the old design, scale for mobile, console and PC, import the frame from
Figma, the glow under the highlighted weapon changes with the colour of the hovered gun, the hovered weapon or ability gets
the white outline, the 2 splats appear when RANDOM is hovered, show all the weapons and abilities the player has, and add
anything missing from the previous plan.

**LIVE in WIP Studio. Not published.**

## What is live

- `StarterGui.UI.EquipScreen` = the runtime template from Figma 1848:98 (`Version = "GameLoadout"`), bound by
  `EquipController.EquipViewV5` through the `EquipView` dispatcher. The screen's name is unchanged, so nothing else moved.
- Parked: `Drafts.EquipScreen_V4` (the 10-27 screen, the rollback), `Drafts.EquipScreen_GameLoadoutImport` (the raw import).

| The request | How it is built |
|---|---|
| 1. Same effects, tweens, animations | `EquipViewV5.Motion` copies `EquipViewV4.Motion`: appears 0.5 s after a join (0.25 s after a death), selection pop x1.15 -> 1 / 0.12 s, pictures pop x0.85 -> 1, 0.02 s apart, hover x1.1, press x0.9, picks swap at once, gone 0.3 s after the last pick, shake + toast on SPAWN too early, punch on a refused save. New: the column eases to the new selected slot in 0.12 s. |
| 2. Mobile, console, PC | Everything in scale on one 16:9 board; phones get their own per-section layout (`EquipViewV5.PhoneLayout`: slots x1.4 with no slot under 92 design px, cards x1.25, title and RANDOM shifted right of the slots). Pad: selection on cards, slots and RANDOM; LB / RB step slots. Device check below. |
| 3. Import from Figma | `Drafts.EquipScreen_GameLoadoutImport`: 73 parts, record `reference/game_loadout_figma_export/README.md`. |
| 4. Glow colour | The Glow is a white picture coloured by `ImageColor3`: the rarity colour of the gun under the pointer (card or filled slot), else of the selected slot's own item, else the design's purple (empty slot). `EquipViewV5.GlowColors` = the five RaritiesMain colours. |
| 5. White outline on hover | Each card carries the user's normal and "(Hover / Selected)" looks as layers (`Normal`, `Highlight`). The card under the pointer or pad selection wears Highlight, else the item already in the slot. A hovered unselected slot gets a white outline too. |
| 6. Splats on RANDOM | The two splats are hidden at rest, pop out (out-back, 0.18 s) while RANDOM is hovered, shrink away (0.1 s) on leave. Pad selection counts as hover; on touch they show while pressed. |
| 7. All owned items | The list is every item the player owns for the slot, 5 a row, each row centred, shrinking only if a list ever would not fit. Items not owned are left out. |

## Behaviour the Figma frame does not show

- **RANDOM's press** picks a random owned item for the slot being picked, through the normal pick flow, never the item
  already in the slot when there is another. Hidden when nothing is being picked.
- **RANDOM's position:** right under the last row of cards, not at Figma's spot at the very bottom, because the lobby's PLAY
  (design y 796-930) and the death screen's SPAWN / LOBBY (y 911-1011) stay on screen there. The gui attribute
  `RandomAtDesign = true` puts it and the toast back at Figma's spot. The toast sits under RANDOM.
- **Reversal of the 10-27 D9 ("locked items stay in the list"), stated:** the list now shows only what the player owns (item 7).
  The gui attribute `ShowLocked = true` brings the shaded locked cards back.
- **Slot words** are Primary / Secondary / Utility / Ability (the Figma sample said Primary only; the game has no Melee slot).
- **Number keys 1-4 open the slot wearing that digit** (user 2026-11-08: "Keys pick slots"; this reverses the 10-17 D15 rule, on this screen only). 5-9 and 0 do nothing here and stay unbound. Cards are picked by mouse, touch or pad. `EquipController.numberKey`; rolling back to V4 restores number keys picking cards.
- Carried over unchanged: blank slots at join and prematch, only the lobby's button deploys, auto-save of every pick, the
  same screen after every death, no "Random" tile, Q / E and LB / RB step slots.

## Code

| Script | Bytes | Checksum | Local copy |
|---|---|---|---|
| EquipController.EquipViewV5 (new) | 49407 | 3283558053 | `code/EquipViewV5.lua` |
| EquipController.EquipView (dispatcher: V5 first) | 4281 | 2667726679 | `code/EquipView.lua` |
| EquipController (V5 joins the V4 rules, `listedItems`, `numberKey`, `backdropDim` + `stepDim`) | 63770 | 1418831274 | `code/EquipController.lua` |
| Tests.Equip.EquipViewV5.spec (new, 32 cases) | 38911 | 4006833410 | `code/specs/EquipViewV5.spec.lua` |
| Tests.Equip.EquipView.spec (knows V5) | 27282 | 2963671468 | `code/specs/EquipView.spec.lua` |

`before/` holds the scripts as they were. Template builder: `template_v5.lua` (run inline, HTTP into Studio is blocked). Applied after it, in Studio: `Templates.Card.Selected` renamed `Highlight` (the `.Selected` property shadows that name), and the gui attributes `RandomAtDesign` / `RandomAtDesignNote`.

## Checks

- Import: 0.00 px against Figma at 1080p, no section off screen and no new overlap at 11 sizes, 0 anchors off, no squeezed text.
- Runtime device check at 11 sizes (iPhone SE to 4K; 8 cards, toast up, RANDOM hovered, widest word): nothing off screen; RANDOM's panel ends above PLAY's top (y 796) on every size; phone cards 76-79 px, every phone slot at least 44 px; touch hit areas are grown by UiFx.
- Specs: Equip 213 passed, 0 failed; UIKit 141 passed, 1 skipped. Full suite: 7987 passed, 5 failed, 94 skipped. The 5, none from this screen: the known TestingMap validation; `InputCamera/Settings` (today's PartyUI added the setting `PartyInvites`, the spec's list was not updated); `Data/ItemRarity` (the match HUD's WeaponName gradient against ItemRarity); two `Hud/HudScreens` CombatText Pop cases (`Hud` has no Equip reference).
- Live playtest (Studio in front, 14 fps): bound `Design = V5`. Real mouse hover on the Shotgun: Highlight on and the glow blue (`0192f5`). Real mouse hover on RANDOM: the splats. Real click on RANDOM: Burst Rifle picked, the one-item Secondary filled itself, the column moved to Utility. Real lobby join: opened blank 0.20 s after the press, shown 0.58 s; PLAY too early: toast "Pick your primary first", no deploy; last pick: the screen gone at 0.36 s, the player deployed with the picks. After deaths: keys live 1.20 s after the death, the loadout in the slots, the slot's item highlighted, the glow in its colour; E and key 1 changed Utility to the Grenade and the respawn used it. No Equip errors on client or server.
- Studio test profile: loadout now Burst Rifle / Pistol / Grenade / Ink Tempest.

- Number keys (2026-11-08, after the user's pick): Equip 215 passed, 0 failed; UIKit 141 passed, 1 skipped (the full suite was not re-run for this 4-edit change, gated on V5). Live, through the real key handler: at a join 3, 2, 4, 1 each opened that slot and its list with nothing picked; a real keyboard press of 3 did the same; 5 is unbound. After a death: keys live 0.86 s after the death, 3 opened Utility, a card still picked (Grenade), 2 opened Secondary, and the respawn used the Grenade. With a digit used during the join the screen was gone 0.32 s after the last pick. One earlier run measured 2.95 s with Studio behind the Claude window; the repeat at normal frame rate was 0.32 s. No Equip errors on the client.

## The darker world (2026-11-08, user: "in the game, make it so that the background in the game gets darker like the figma frame")

Figma's background `1848:99` is a world picture with a black fill at 80 % on top. The game does the same: a black full-screen layer at 80 % over the blurred world, in its own runtime ScreenGui `EquipBackdropDim` (DisplayOrder -10, no insets), below every other screen (LobbyScreen 40, SplattedScreen 22, EquipScreen 53; the lowest other order in use is the lobby's touch pad at -5), so PLAY, the death screen and the HUD stay bright. It fades with the screen's blur (0.3 s each way) and is destroyed when the blur is gone. `EquipController.stepDim`; only with the V5 view.

- Strength: the gui attribute `BackdropDim` on `UI.EquipScreen` (0.8 = Figma; 0 = off).
- Specs: Equip 217 passed, 0 failed; UIKit 141 passed, 1 skipped (the full suite was not re-run).
- Live: at a real join the layer reached 80 % in about 0.2 s (10 fps), order -10 under the lobby at 40 and the Loadout Select at 53 (`captures/04_live_join_dark_world.jpg`); after a death the world was dark with the ink frame and "Splatted!" bright (`captures/05_live_after_death_dark_world.jpg`); the layer was gone after the deploy and after the respawn. No Equip errors on the client.

## Legendary shine (2026-11-08, user: "For all Legendary cards have there be a shine that flows through. (Just like how the spawn button looks)")

Every Legendary card on this screen (today that is the RPG) has a soft white band crossing it, the lobby PLAY button's band: the same gradient, tilted 20 degrees, a 0.8 s linear pass every 2 s (`EquipViewV5.LegendaryShine`; a spec keeps Period and Pass equal to the lobby's `Motion.Spawn`). The first pass starts 0.2 s after the pictures start popping, and all Legendary cards pass together.

- Template, editable in Studio: `Templates.Card.LegendaryShine` (the normal card's shape) and `LegendaryShineHover` (the slanted hover look's shape), each with a UIGradient `Band`. ZIndex 4: over the gun and the name, because the gun fills most of the card and a band behind it barely showed (seen on screen). `Lock` went from ZIndex 4 to 5 so the padlock stays on top.
- Strength: `ImageTransparency` on the two pictures (0.5). Lower is brighter. PLAY's own band is weaker (0.72) because it sits on a dark fill; on orange that is too faint.
- Masks: `rbxassetid://108671130861438` (the normal card's existing white background) and `rbxassetid://111157340206834` (new, `art/legendary_shine/highlight_mask.png`: the hover background's alpha in white).
- Code: `EquipViewV5` 54630 bytes, 547510747 (`legendaryShines`, `stepShine`, Inspect `Shining`; since the Weapons / Inventory round it uses `UI.CardShine`). Spec `Tests.Equip.EquipViewV5.spec` 47030 bytes, 788591597 (+ 4 cases). Local copies in `code/` match.
- Off: delete the two pictures from `Templates.Card`; the binder does nothing without them.
- Specs: Equip 225 passed, 0 failed; UIKit 141 passed, 1 skipped (the full suite was not re-run: the change is only in this screen's binder and card template).
- Live playtest (53 fps): the RPG card's band went -0.98 to 0.99, on about 40 % of the time; on screen in the normal shape (`captures/10_legendary_shine_live.jpg`), the hover shape in an Edit preview (`11_...`, zoom `12_...`). No script errors.

## Legendary shine on Weapons and Inventory (2026-11-08, user: "Yes, add them")

One shared module now holds the band and the timing: `Client.UI.CardShine` (2031 bytes, 2817046320; local `code/CardShine.lua`). Every exact edit: `legendary_shine_edits.json`, spec edits `legendary_shine_spec_edits.lua`.

- **Weapons** (`WeaponsScreenFinal` 145712 / 3513548386, `WeaponsMotion` 36892 / 10982863): any card with `Rarity == "Legendary"`: the RPG and Legendary skins in the EDIT view. Runtime pictures `ShineRest` (the rest shape, Plate's picture) and `ShineSel` (the selected look's tilted shape, SelPlate's picture), ZIndex 7: over the gun, under the lock and tags. They fade with the card and sweep at 0.5 strength. Locked Legendary cards shine too.
  - **Reversal, stated:** the FinalWeapons plan's D25 pick was one sheen on select and no idle loops. For Legendary only that is reversed by the user's request; Epic keeps the one sheen. `WeaponsMotion.LegendaryShine = false` restores E6's single sweep on Legendary.
- **Inventory** (`InventoryScreenFinal` 132254 / 1646174670): crates and consumables have no rarity, so "Legendary" = a card in the Legendary colour (`Orange`): today only the Koi Crate. Template `Final.Templates.Card.LegendaryShine` (Plate's white picture, ZIndex 8: over the crate and the name, under the xN; ImageTransparency 0.5 = strength; fades with the card). Off: delete that picture.
- Specs: `Tests.UIKit.CardShine.spec` new (1976 / 1824610798, 3 cases); `Tests.Lobby.WeaponsScreenFinal.spec` 39605 / 3579609923 (+ 2 cases); `Tests.Inventory.InventoryFinal.spec` 44981 / 665728017 (+ 1 case).
- Filters: Lobby/Weapons 222 passed, Inventory 353 passed, UIKit 144 passed (1 skipped), Equip 225 passed, 0 failed in each. Full suite: 8032 passed, 4 failed, 94 skipped. The 4, none from this change and all seen before today's shine work: TestingMap validation, Data/ItemRarity's match HUD gradient, two Hud/HudScreens CombatText Pop cases.
- Live playtests: Weapons RPG card, band -0.84 to 1.00, on 1.61 of 4 s; selected, the band moved to the tilted shape (rest 0.00 s, selected 0.80 of 2.4 s). Inventory Koi Crate, band -1.00 to 1.00, on 1.68 of 4 s. Seen on screen: `captures/13`-`16` (13 and 15 are a frozen copy of the band placed for the picture; 14 is the live one). No script errors.
- **Guns missing in two playtests, explained (no code change):** Studio's main window had been minimized. macOS then gives it nothing to draw 3-D on, so the world and every ViewportFrame came out blank while the UI still captured normally (cards with flat pictures, like the Loadout Select's non-skinned guns, looked fine). Blank even in Edit mode with no game code running. Restored the window: the 3-D view drew at once, and the Weapons screen showed its cards' guns, the centre gun and the band crossing the RPG, in both card shapes (`captures/17`-`19`; frozen band copy for the picture). The window was minimized again afterwards.

## Legendary shine: whiter, the bundle's look (2026-11-08, user: "The shine should be more white (You can actually take inspiration of how the bundle shine looks)")

The bundle pop-up (`MonetizationPackScreen`, `StoreButtons.Band`) has a plain white band with one sharp soft peak, narrower than PLAY's, and it runs behind its chest. The Legendary band now uses that shape (transparent to 0.38, solid at 0.5, transparent from 0.62) at 0.9 white (the bundle's 0.45 sits on a bright card; these cards go dark at the bottom, where 0.5 read as grey), and runs **behind the gun and the name** on all three screens. Timing stays PLAY's (0.8 s every 2 s). Picked by eye from `captures/24_compare_bundle_and_candidates.jpg` (option B).

- `UI.CardShine`: `Strength = 0.9`, the band's keypoints (2023 / 3479491734). `EquipViewV5` 54679 / 14339846 (comment only). `WeaponsScreenFinal` 145767 / 3084571331: card z = Shine 6, Render 7, Sheen 8, Lock 9, Tag 10, NameTag 11.
- Templates, strength = each picture's ImageTransparency (0.1): Loadout `Templates.Card`: both bands z 2, Render 3, Title 4, Lock 5. Inventory `Final.Templates.Card`: band z 6, Art 7, ItemName 8, Subtitle 9, Count 10.
- Exact edits: `legendary_shine_white_edits.json`, `legendary_shine_white_templates_and_specs.lua`.
- Specs: `CardShine.spec` 2476 / 1038289229 (+ 1 case), `EquipViewV5.spec` 47016 / 936642216, `WeaponsScreenFinal.spec` 39605 / 3750393745, `InventoryFinal.spec` 44983 / 4217961367. CardShine 4 passed; Equip 225; Lobby/Weapons 222; Inventory/InventoryFinal 27; 0 failed (the full suite was not re-run: band numbers and layer order only).
- Live: bands sweeping on Inventory (-0.84 to 1.00), Weapons (-0.95 to 0.88) and Loadout Select, 0.80 s on in each 2.2 s sample. On screen with a frozen copy of the band: `captures/20`-`23`, `25`. No script errors.
- Seen once: forcing a Legendary card's hover look on for the first time showed it without its orange art for a capture; it was there a moment later (pictures are preloaded but drawn on first show). Studio at 15 fps; not checked further.

## Rollback

Run `rollback.lua` (1935 bytes, 3833150563; paste it into Studio, HTTP is blocked): `UI.EquipScreen` goes back to
`Drafts.EquipScreen_V5` and `Drafts.EquipScreen_V4` comes back as `UI.EquipScreen`. No code change: every V5 rule is gated
on `view.Design == "V5"`.

## Not seen live

- A real phone and a real gamepad: covered by the device check and the specs (pad selection, phones).
- The prematch (matchmaking) open: the controller's path is unchanged, not run today.
- Not published: the live game still has the 10-27 screen until the place is published.
