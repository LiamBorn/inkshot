# Piece B "cards": the FinalV5 weapon panel (GunSlots CardLook = "Showcase")

2026-11-18, helper B of the FinalV5 build (contract `reference/gameplay_ui_build/CONTRACT.md`; plan
`reference/gameplay_ui_plan/PLAN.md` §5 M7–M10 + round 3, D8 / D11 / D12). Only the draft template and the Cards module
changed. The live FinalV4 template is untouched, and the FinalV4 "Frames" look runs the same code as before.

## What changed

### Template: `StarterGui.UI.Drafts.GameplayHUDScreen_FinalV5.Screen.GunSlots`

The builder is `code/template_cards.lua`. It is idempotent: it keeps the GunSlots frame, sets its box and attributes, and
deletes and rebuilds every child. Paste it into execute_luau.

- **Before:** the FinalV4 clone (Frames look: Slot1–3 with Square / Held / Title / Badge, the tier-state WeaponName, 553 × 134).
- **After:** 48 descendants, every GuiObject at AnchorPoint 0.5.
  - **Section:** board x 1360–1866, y 873–1038 (506 × 165). Position (0.840104, 0.884722), Size (0.263542, 0.152778).
    UIAspectRatioConstraint 506 / 165 (FitWithinMaxSize, Width).
    Attributes: `SlotStyle = "Cards"`, `CardLook = "Showcase"`, `DesignW` 506, `DesignH` 165, `FigmaNode`, `Note`.
  - `WeaponName`: a TextLabel in LuckiestGuy, TextScaled, white, TextTransparency 0.2, right-aligned.
    Box x 1350–1492.5, y 966.6–987.6. It measures 133 × 20 board px for "ASSAULT RIFLE"; the board has 131 × 21.
  - `Bracket`: the Bracket picture at (1477, 885.2, 48 × 132).
  - `Slot1-3`: ImageButtons (the taps), 121 × 121 at x 1579.5 / 1697.9 / 1816.4, y 944.5.
    - `Card`: holds `CardPose` (UIScale: 1 on slot 1, 0.82 on slots 2–3 in the Edit view) and the card's parts:
      - `SlotFrame` (1488, 855.4, 183 × 180) and `Loaded` (1519.9, 887.8, 120 × 97): the held look.
      - `Face`: UIGradient #F5F6F5 → #C6C5C6, 121.2 × 121.7, so 99.4 × 99.8 at 0.82. Its `Strip` is white, 9.4 (7.7 at 0.82).
      - `Empty`: the SlotCardEmpty picture at (1517, 884.4, 125 × 100), with a `Cut` UIGradient (Rotation 90).
      - `Flash`: red, on stand-by.
      - `Render`: the gun box, 108 × 74 card px at (60.5, 52), −6°.
    - `Badge`: a sibling of Card, so the card's UIScale leaves it alone. #2B3348 @ 0.1, UICorner 0.14, 28.8 px, centre
      y 1023.3. Its `Key` is LG, TextScaled, 22 px tall.
- The art ids are those in the contract's art table.
- Stand-by parts carry `Note` attributes.
- No ammo parts (round 3).

### Script: `MatchHud.Screens.GameplayHUDNew.Cards`

| | bytes | checksum |
|---|---|---|
| before (pull = `before/checksums_2026-11-18.txt`) | 58857 | 1570574898 |
| after (live, = `after/Cards.lua`) | 88808 | 2395734415 |

All five hunks went in as one atomic `multi_edit` (`code/build_after.py` builds `after/Cards.lua` from `before/Cards.lua`):

1. A new block before `return Cards`, part 1: `Cards.Panel` (the tunables), the pure helpers `Cards.className`,
   `panelCut`, `cutSequence`, `quadOut` and `ghostAlpha`, the tween helpers, `ghostOf` (GunGhost), `panelGunBox` and
   `panelCard`.
2. Part 2 of the same block: `PanelRow` (`Cards._panelNew`, `_gun`, `_track`, `_drawGun`, `_drawBadge`, `_drawName`,
   `Step`, `Pressed`, `Refused`, `Reset`, `Inspect`, `Destroy`), the same API as Cards.
3. The header: a short paragraph about the Showcase look.
4. `Cards.lookOf` returns "Showcase" for `CardLook = "Showcase"` (still "Frames" or "Classic" otherwise).
5. `Cards.new`: right after the SlotStyle check, `if Cards.lookOf(root) == "Showcase" then return Cards._panelNew(ctx) end`.
   It is the only path into the new code; the Classic and Frames code paths are byte-for-byte unchanged.

Before the push, the whole after-source was staged in Studio. It matched the local build by checksum, was
compile-checked, and passed a dry run of all four spec filters through a FreshRequire loader seeded with it. One compile
fix came out of the dry run: an ambiguous `(Cards._gun :: any)(...)` call line. After the push, the live source equals the
staged draft byte for byte.

### What the Showcase binder does

| # | Behaviour | How |
|---|---|---|
| M10 | Switch | The new card's CardPose goes 0.82 → 1 and the old one's 1 → 0.82 (0.12 s Quad Out; a new switch starts from where the card is). The held look (SlotFrame + Loaded) cross-fades with the idle look (Face + Strip) in 0.08 s Quad Out. The name changes on the frame of the switch. The held slot draws on top (ZIndex 4). |
| D11 | Name | The held gun's class in capitals, from the lobby's `WeaponsModel.Classes` (fallback table `Cards.Panel.Classes`): ASSAULT RIFLE, BURST RIFLE, SHOTGUN, SNIPER, PISTOL, LAUNCHER, GRENADE. The tier states / `lib.ShowName` are never used on this look. |
| M7 | Empty | When the held gun's `Ammo` is 0 (and `MagSize` > 0), `Empty` shows at once, full. The gun greys: the colour view is hidden and `GunGhost` (a lit white copy of the model, ambient #C4C6CC) shows at 0.45 transparency over the dark card. |
| M8 | Reload | While `Reloading` with `ReloadEndsAt`, the dark card's `Cut` steps up from its bottom (row 195/200) to its top (row 4/200), linear. Progress runs from the moment the client saw the reload to `ReloadEndsAt` (server time): the live AmmoModel / GameplayScreen rule, so the card and the crosshair's reload ring move together. |
| M9 | Done | The reload counts as finished when it stops within 0.15 s of `ReloadEndsAt` (the live W4 rule). The dark card and the grey go at once. GunGhost switches to flat (unlit) in `GhostColor`, holds 0.12 s at full, then fades out in 0.5 s Quad Out over the colour gun. An `Ammo` of 0 within 0.4 s of the end is treated as the old count (the GameplayScreen rule), so the card does not flicker dark. |
| D8 | Switch during a reload | The switch cancels the reload (the server's rule). The holstered card stays dark, all of it, if its magazine was empty when it left your hand. A cancelled manual reload with rounds left is not dark. Back in hand, the server's auto-reload recedes it. A splat (`Alive` false) or another gun in the slot clears the dark state. |
| D12 | Guns | The live 3-D render with its skin, through the existing `Cards._gun` (WeaponModels.icon + the live soft shadow `GunShadow`), plus `GunGhost`. |
| W1 | Entrance | At the HUD's Weapons beat, each card rises 36 px and pops 0 → 1.12 → 1 (0.07 s apart). Badges pop 0.1 s after their card. The name and bracket fade in 0.08 s at +0.42 s (no stamp). |
| W6 | Refused switch | An empty slot, or a slot pressed while splatted: the card shakes ±3 px (0.3 s), the `Flash` goes red (0.55 → 0 over 0.35 s), the badge flashes red, and the error sound plays. A tap on a card asks for the slot through `lib.Act("Slot", i)`. |
| — | Touch | The live TouchSlots row (0.5, 0.925), with the cards' centre (the midpoint of Slot1 and Slot3) on it. Badges, name and bracket are hidden. A tap switches. |
| — | Pad | The badges flip in 0.22 s to the d-pad glyphs ◀ ▲ ▶ (`Cards.badgeText`; LG measures them 16.9 × 21.9 board px, so the glyphs exist). |
| — | Ammo | None anywhere (round 3). |

`Inspect()` returns: `Look = "Showcase"`, `Held`, `Weapons`, `Skins`, `Scales`, `Blends`, `Dark`, `Recede`, `Ghost`,
`Badges`, `Name`, `Reloading`, `Beat`.

### Choices to flag

Each is one constant in `Cards.Panel`, so it can be changed in a single hunk.

1. **`GhostColor` #929292.** I measured the video at 2:07.2: the flat silhouette is about 146 grey over the light card. The
   plan's preview drew #D6D6D6, which barely shows on the light face (#F2F2F2 → #D0D0D0). The contract says "flashes
   light"; set #D6D6D6 for the plan's preview look.
2. **`IdleGunFade = 0`.** The guns on the cards you don't hold stay solid, as on the board and in the video. The live
   cards' 10-20 fade to 50 % is not carried over.
3. **`Shadow = true`.** The live cards' soft drop shadow is kept under the gun, for readability on the light faces.
4. **Gun box `Gun = { 60.5, 52, 108, 74, -6 }`.** The pose is untuned until the visual check. The GunSlots attributes
   `GunPanel` (Vector3 cx, cy, rot) and `GunPanelSize` (Vector2) tune it live without code.
5. **Name and bracket on touch.** Both are hidden there (the live touch row has no name). The plan's phone still showed both.
6. **Pace rule.** Unlike the live look, there is no stamp or glow sweep on the name and no badge bump on a switch.

## Spec: `ServerStorage.Tests.Hud.FinalV5Cards.spec` (37103 bytes, checksum 3589818213; `after/FinalV5Cards.spec.lua`)

Created with multi_edit as `FinalV5CardsSpec`, then renamed. It uses absolute requires, so it also runs from another root.
It reads the draft before the swap and the live template once that says FinalV5. FinalV4 is read from the live template
or from `Drafts.GameplayHUDScreen_FinalV4`. Rigs are clones parked in ServerStorage and destroyed after each case.

It has 12 cases:
1. The template (every board box, the art ids, the badges outside the card, no ammo parts, anchors).
2. The pure helpers.
3. Binding.
4. M10.
5. M7 / M8 / M9.
6. D8.
7. W1.
8. W6.
9. Touch + pad.
10. No ammo text + Destroy.
11. **FinalV4 unchanged:** Frames binds, sizes 144 / 115, the name goes through ShowName, and the classic constants are unchanged.
12. Through GameplayHUDNew on a real Store.

## Spec results (filtered runs only)

| Filter | Dry run (staged draft) | Live, after the push | After the lead's swap (FinalV5 live, ~01:40 UTC) |
|---|---|---|---|
| Hud/FinalV5Cards | 12 / 0 | 12 passed, 0 failed (4.4 s) | 12 / 0 |
| Hud/GameplayHUDCards | 20 / 0 | 20 / 0 | 20 / 0 |
| Hud/WeaponsFrameSettings | 11 / 0 | 11 / 0 | 11 / 0 |
| Hud/GameplayShowcase | 15 / 0 | 15 / 0 | 15 / 0 |

The first dry run failed one case: `WeaponName.TextScaled` was false. Setting `TextWrapped = false` switches TextScaled off
in Roblox, so the builder no longer sets it.

## Edit-mode visual check

**Blocked.** The Mac's screen was locked from about 01:00 UTC (front app loginwindow, RenderStepped 0/s), and
`screen_capture` timed out. The preview copy was removed right away.

What is ready:
- `code/preview_cards.lua` puts 11 states on one screen: rest at the board spot, M7, M8 50 %, M9 +0.05 / +0.35 s, M10
  +0.04 s, pistol held, D8 holstered, pad, W6, grenade.
- `code/compare_capture.py <capture> <prefix>` writes the rest-vs-board sheet with its mean difference, plus a sheet of
  every cell.

What was checked numerically without the screen: the text sizes (name 133.3 × 20.2 board px against the board's
~131 × 21; key line 22) and that the arrow glyphs exist.

## Owed

- **Visual check** once the screen is unlocked: run the preview, capture, then compare.
- **Gun pose tuning** from that check.
- **Live checks (lead):** switch, empty, auto-reload recede, done flash, a switch during a reload and back, touch row, pad badges.
- **Specs that needed a change at the swap:** all three were already done by the lead when I checked (~01:40 UTC):
  - `Hud/GameplayHUDCards` `cardTemplate()` now leaves the Frames and Showcase looks to their own specs.
  - `CrossPlatform/TouchLayout` and `SuperJump/Map/MapHint` `layoutCards()` return early on Showcase.
  - `Hud/GameplayHUDNew` is pinned to the parked FinalV4.
