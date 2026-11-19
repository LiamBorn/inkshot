# Loadout Select cards in the new rarity design (2026-11-14)

The user: "Change the Loadout Select Weapon Frames to match with the new design".

**The new design** is Figma "Weapon Selectors · Rarities" 1898:162 (InkShot): the card texture "Card Texture · Sunburst"
(sunburst, checker, four blurred sparkles, white) plus a corner stripe (band + triangle) in each rarity's light colour. The match HUD
(11-09), the Weapons screen (11-10), Inventory and Shop already use it. The Loadout Select still had the 11-08 halftone.
The Figma GameLoadout frame 1848:98 still shows the old cards: not changed.

**In WIP Studio, not published.** Only the card texture changed. Faces, rarity colours, shade, gun, name, hover tilt and white edge,
motion, glow, RANDOM and the Legendary shine are as before.

- Template `UI.EquipScreen.Screen.Board.Content.Templates.Card`: `Normal.Texture` = the Weapons screen's rest picture
  (rbxassetid://139551074510391, pos 0.5016, size 0.9486) and `Highlight.Texture` = its tilted Selected picture
  (rbxassetid://88312553113766, pos 0.5026 / 0.5034, size 0.9543), each with a child `Accent` (73043176014502 / 87598737207504, white).
  The Loadout and Weapons cards share the same face boxes (0.9429 rest, 0.9429 x 0.9486 tilted), so the Weapons boxes carry over as is.
- `EquipViewV5.setTier` tints each look's `Texture.Accent` with `WeaponsFinalModel.accent(tier)` (the Weapons cards' colours:
  Common d1d1d1, Uncommon b1f1b5, Rare b1d7f1, Epic e2b1f1, Legendary f1d6b1). EquipViewV5 61385 / 849206854 (was 60813 / 2056581855
  today, after other sessions' edits).
- Spec `Tests.Equip.EquipViewV5.spec` 48068 / 3753343407: contract + 1 case (each look's stripe in its tier's accent).

**Checks:** Equip 247 passed, UIKit 145 passed (1 skipped), 0 failed. Edit preview with all five tiers and the RPG hovered
(`captures/preview_all_tiers_rpg_hovered.jpg`, `figma_row_vs_loadout.jpg` = the Figma row above the game's cards). Live playtest:
the Loadout Select opened with the new cards and pictures loaded, the slot's Sniper in the tilted look with its purple stripe
(`captures/live_loadout_new_cards.jpg`); 0 script errors (only Studio's own plugin-load lines).

**Rollback:** `rollback.lua` (paste in the command bar): the old halftone pictures and boxes back, Accent removed; the binder's tint
is inert without Accent.

**Not seen:** a real phone or console (the texture is part of the card, which already scales).
