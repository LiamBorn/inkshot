# HUD fixes after the card row (2026-10-19, evening)

> "Do these fixes 1. The 1-10 top players scale them up. Make it so that its more visible for players to see 2. On the
> weapons list on the bottom right, remove the name within the weapon slot, and make the weapon icon look more clear,
> make it bigger (See 2nd Image) 3. change the font of the kill feed to match the font on all the other fonts on the
> HUD fredeko"

The second image was the reference video's shop cards: big guns lying corner to corner across tall cards, poking out
of the top right.

## What changed (all live in WIP; pushed by `push1.lua` from `push1.json`, checksum-guarded)

| Script | Before | After | Change |
|---|---|---|---|
| `MatchHud.Screens.GameplayHUDNew.Trythis` | 65058 / 1915614955 | 67917 / 3424375660 | roster scale |
| `MatchHud.Screens.GameplayHUDNew.Cards` | 43637 / 3433084647 | 47039 / 3338058829 | card titles, guns |
| `MatchHud.Screens.GameplayScreen.StripFeed` | 54850 / 1350334001 | 55096 / 1068971436 | feed font |

Pre-change copies: `code/before/`.

1. **Top 1-10 roster bigger.** `Top.Ally` / `Top.Enemy` (the two card rows) get a runtime UIScale `RosterScale`, and
   their inner top corners stay put, so the middle and the meter don't move. The scale is `Trythis.rosterScale(n,
   pitch, card)`:
   - It is ×1.4 (`Trythis.RosterScale`) up to 8 players a side.
   - With 9 or 10 a side it shrinks so the outermost card still ends `Trythis.RosterRoom` (538) design px from the
     middle, short of the kill feed (x 1508) and the Leading! badges: ×1.243 at 9, ×1.122 at 10.
   - It eases at `RosterRate` 6/s when players join or leave.

   Cards, ranks, HP bars, kills, outlines and bursts all scale with the row. The slot code is untouched: positions are
   still the template's.
   - Rollback: set `Trythis.RosterScale = 1`.
2. **Weapon cards.**
   - The in-card title is hidden (`Cards.ShowTitles = false`). The GunSlots attribute `ShowTitles = true` shows it again.
     The text is still kept up to date.
   - The gun is bigger. It lies along the card's diagonal (-42°): square box { 50, 46, 132, 60 }, held box
     { 64, 56, 160, 72 } (design px of each face). A long gun spans corner to corner and pokes out of the top right; a
     short one (pistol, grenade) fills the card's height.
   - It is clearer:
     - lit brighter (Ambient 165 / 165 / 172 and white light, against WeaponModels.icon's 120 / 120 / 132);
     - over a soft drop shadow: a runtime ViewportFrame `GunShadow`, a dark copy of the model (#080E20 at 62 %
       transparency) offset 2 % / 5 % of the gun box down-right, whose camera follows the gun's.
   - The weapon name LEFT of the cards (WeaponName) is unchanged.
   - Rollback: `ShowTitles = true` for the titles; the old boxes are in `code/before/Cards.lua`.
3. **Kill feed font.** `StripFeed.FontName = "FredokaOne"` (was "Barlow", the Figma's ExtraBold Italic), so names and
   event words are in the HUD's font. The FredokaOne width table was already in StripFeed, so rows lay out exactly.
   - Rollback: `StripFeed.FontName = "Barlow"`.

## Checks

- Detached run (Edit, no drawing needed):
  - `rosterScale` gives 1.4 / 1.4 / 1.394 / 1.243 / 1.122 for n = 0 / 5 / 8 / 9 / 10.
  - 5v5: RosterScale 1.400 and the Ally row's centre moves to 0.2117 (inner edge kept). 10v10: 1.124.
  - Titles are hidden on all three cards. Each gun is mounted with Ambient 0.647 and has its GunShadow.
  - The gun box is 1.32 × 0.60 of the card at -42°.
  - `StripFeed.FontName` = FredokaOne (`rbxasset://fonts/families/FredokaOne.json`).
- Edit preview, 5v5 (`../weapons/preview_cards.lua`, patched to 5 a side): the roster is visibly bigger, with no
  overlap with the pills, the Leading! badge or the feed, and the cards show no titles. Studio drew no 3D in these
  captures (black scene), so the guns themselves aren't visible there.
- Specs (cards-specs session, `../weapons/specs_NOTES.md` round 3): Hud/GameplayHUDCards 19/0, Hud/StripFeed 16/0,
  Hud/GameplayHUDNew 18/0, Hud/HudCues 18/0, CrossPlatform/TouchLayout 25/0. No script bug.
- On screen: the user's own playtest screenshot (2026-10-20) showed the bigger roster, the cards without names, the
  bigger guns and the FredokaOne kill feed.

## Round 2 (2026-10-20): faded unequipped guns, bigger slots

> "For the Weapons Slots on the bottom right, can you fade out the weapons that aren't equipped. Also can you make the
> slots a little bit bigger, so you can see more of the detail within the slots"

Cards changed from 47039 / 3338058829 to 48273 / 2471435761 (`push2.lua`; pre-change copy `code/before_round2_Cards.lua`).
- **Faded guns:** on a card that isn't held, the gun's ViewportFrame is 50 % see-through (`Cards.IdleGunFade`) and its
  GunShadow fades with it (0.62 → 0.81). On a switch both cross over with the face's 0.12 s fade; the held gun is
  solid.
- **Bigger slots:** ×1.15 of the Figma: 115 px cards, the held one 144 (`Cards.Idle` / `Cards.HeldSize`), badges 29 px.
  The row keeps its right edge (x 1883) and bottom (y 1016) and now starts at x 1469. The faces, gun and title scale
  with the card, and the name still ends 8 px left of Slot1.
- Rollback: `Cards.Idle = 100`, `Cards.HeldSize = 125`, `BADGE_PX = 25`, `Cards.IdleGunFade = 0`.

Checks:
- Detached run:
  - Held 1: 144 / 115 / 115 at x 131 / 295 / 430, right edge 545; gun transparency 0 / 0.5 / 0.5, shadow 0.62 / 0.81 / 0.81.
  - Mid-switch (+0.07 s): the fades cross over (0.28 and 0.22).
  - Held 3: 115 / 115 / 144 from x 131 to 545.
- Edit capture (`captures/round2_preview.jpg`, `captures/round2_cards_zoom.png`): the held Koi AK is solid and the
  sniper and RPG cards' guns are faded. This time Studio drew the 3D, so the guns are visible.
- Specs (cards-specs session, round 4): Hud/GameplayHUDCards 20/0 (a new fade case), Hud/GameplayHUDNew 18/0,
  CrossPlatform/TouchLayout 25/0, SuperJump/Map/MapHint 4/0. No bug in Cards.
