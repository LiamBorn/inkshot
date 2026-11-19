# FinalV5 piece A "hud" (2026-11-18)

Contract: `reference/gameplay_ui_build/CONTRACT.md` piece A. Plan: `reference/gameplay_ui_plan/PLAN.md` (D1, D2, D3, D5, D9,
D10, D18, D29; M4, M5, M11; §6 phones).

Every binder change keys off a part or attribute that only the FinalV5 template has. FinalV4 (the live template until the
swap, the rollback after it) binds exactly as before: spec case 12, plus the FinalV4 filters further down.

## Scripts (exact `multi_edit` hunks; every pull matched `before/checksums_2026-11-18.txt`)

| Script | before (bytes / sum) | after (bytes / sum) | hunks |
|---|---|---|---|
| `MatchHud.Screens.GameplayHUDNew` | 69126 / 2611754077 | 86173 / 93227947 | 18 |
| `GameplayHUDNew.Trythis` | 52460 / 188653275 | 54267 / 2716350370 | 9 |
| `GameplayHUDNew.Final` | 36534 / 998270947 | 37053 / 1007957819 | 4 |
| `GameplayHUDNew.ServerStatus` | 18821 / 3578945920 | 19493 / 1840552531 | 3 |
| `MatchHud.HudMotion` (D1 only) | 14449 / 3916907438 | 15311 / 510546586 | 5 |
| `Final.Announce` (font lines) | 118586 / 262679946 | 120153 / 4270145074 | 11 |
| `Final.Coins` (font line) | 47136 / 3714271942 | 47666 / 2388434862 | 2 |
| `Final.XPFeed` (font lines) | 52696 / 1312951406 | 53319 / 2106413516 | 3 |
| `Tests.Hud.FinalV5Hud.spec` (new) | none | 23586 / 1580436524 | created |

How each push was checked:
- Copies: `before/` (the pulled sources) and `after/` (the hunks applied locally).
- Hunk sources: `code/hunks_ghn.py`, `code/hunks_rest.py` (`code/hunklib.py`). The multi_edit JSON is in `code/edits/`.
- GameplayHUDNew was dry-run first on a scratch clone in ServerStorage. It matched the local after-file and compiled, then
  went live. The scratch clone was removed.
- After the pushes, every script matched its after-file bytes and checksum, and compiled (`loadstring`).

## What changed

### Template: `StarterGui.UI.Drafts.GameplayHUDScreen_FinalV5`

Built by `hud/template_hud.lua` (idempotent: it rebuilds only these parts).

| Part | What |
|---|---|
| `Screen.HealthBar` (new) | Section at the board's Health Bar 2352:83: (25, 935, 349.4 × 108.8), z 7.<br>`TouchPosition` (0.207, 0.335): on touch it sits top left, beside the map card (GameplayScreen's device layouts move it).<br>Parts:<br>• `Outline`: HealthOutline #050505.<br>• `Missing`: HealthFill #F83F54, never cut.<br>• `LastHit`: HealthFill #FFF2F2, stand-by.<br>• `Fill`: HealthFill #21F997.<br>• `Dots`: HealthDots.<br>• `Value`: LG 42.6, white, UIStroke 4.5 #050505 (BaseThickness 4.5); right edge x 371.6, top y 935.<br>The cut pictures carry `ImageRectSize` = their picture's px (980 × 205, 684 × 150). |
| `Screen.QuickPill` (new) | Section at (1720, 823, 152 × 52), z 6.<br>Parts:<br>• `Pose`: UIScale.<br>• `Panel`: QuickPanel at (1719, 822, 154 × 55).<br>• `Flash`: white over the panel's straight run (1731–1859.5 × 828–870), soft ends, stand-by.<br>• `Key` "F": LG.<br>• `Label` "Quick Melee": LG, left 1779, top 843, 12 tall.<br>• `Cooldown`: #000 at 55 % over the key cap, UICorner, `Drain` UIGradient (Rotation 90), stand-by. |
| `Abilities.Ability{X,G,Z}.Key` | A badge under its card (D10):<br>• #2B3348 at 0.1, no stroke;<br>• 28.8 px square, centred, top 7 px under the card's Base;<br>• LG 22 in `BadgePad`;<br>• `Badge = true`, `BadgeBg = 0.1`. |
| `Screen.Player` | Hidden (Note). The binder also hides it at bind. |
| `Screen.Timer` | `ClockRoll = false` (D2). |
| `Screen` | `DuelReland = false` (D1). |

**Measured, not taken from the contract:** the QuickPanel picture's key cap is at 1739.5–1770 × 833–865.5, centred
(1754.75, 849.25). The contract said about (1745.8, 845.4), but the picture and the plan's own pill art agree on 1754.75 / 849.

**Luckiest Guy's capitals sit 0.15 em above the middle of its line box** (ascent 71, descent 30 per 100):
- the `Key` box sits 2.3 px lower (centre y 851.575), so the F is centred on the cap;
- each badge's `BadgePad` is top 0.2326 / bottom 0.0035, so X / G / Z are centred in the badge.

I applied these two to the draft as property updates after the visual check. The builder file carries the same numbers.

### Code

**GameplayHUDNew**
- `Screen.HealthBar` → the Slant look (`stepSlant`, in place of the pill bar's step):
  - Player is hidden and dropped from the map rule.
  - A hit sets the number and the green edge at once. The white chunk (from the new edge to the old) holds
    `LastHitHold` 0.3 s, then fades over `LastHitFade` 0.11 s (Quad In).
  - A rise moves the edge to each new HP over `RiseTime` 0.1 s, linearly (regen's 0.1 s updates).
  - Missing (red) shows the rest. No overheal (D5).
  - Kept: the entrance (pose + pour), the map rule, the ≤ 30 % pulse (×1.06). Dropped: the hit kick and the shake.
  - `showCrop` cuts the box and the ImageRect together, so the slant keeps its shape.
- `Screen.QuickPill` (`stepPill`):
  - Its key is the live Melee key: F; RS / R3 on a pad (KeyHints).
  - Hidden on touch (the live MELEE button is there), under the map, and while `MeleeConfig.Enabled()` is false.
  - The swing source is WeaponController `MeleeChanged`. It is required lazily, and only when `RunService:IsRunning()`;
    specs pass `options.Melee`.
  - On a swing: `Pose` goes 1.1 → 1 over 0.22 s (Back Out); Flash goes 0.22 → 0 over 0.3 s (Quad Out); the cap's shade
    drains top-down over the cooldown (the `GetMeleeCooldown` total, else `MeleeConfig.Cooldown`, else 0.9 s).
- Ability keys with `Badge = true`: the background dims with the letter (0.45 while cooling or SOON).
- GunSlots `CardLook = "Showcase"`: the name's states are not reset at bind and `showName` does nothing; Cards draws the
  name. `Inspect().NameToCards`.
- D1: `Screen DuelReland = false` → `HudMotion:SetRelandHold(Duel?)` at bind; Destroy clears it. `Inspect().RelandHold`.

**HudMotion** (D1 only)
- New `:SetRelandHold(fn?)`.
- `:Reland` plays nothing while `fn()` returns true.
- `Inspect().RelandHold`.

**Trythis**
- `KeyBar Hidden = true` → no hint shows (`hideKeys`). GameplayScreen still owns the bar's own Visible.
- `Inspect().KeysHidden`.
- `textWidth(text, size, font?)` and `fontOf(node)`: the pills' words are measured in their labels' own font.

**Final**
- Timer `ClockRoll = false` → no C2 roll; the text changes at once.
- The colours, the last-10-s kick and overtime stay.
- `Inspect().ClockRoll`.

**ServerStatus**
- The words are measured in their labels' Enum.Font when there is one (Luckiest Guy on FinalV5).
- Montserrat ExtraBold (FinalV4) has no Enum.Font, so it keeps MontserratBold, as before.

**Final.Announce** (font lines)
- `buildFont` is the template's own font (the KillBanner title's) for the parts `build` / `bakeSplat` make.
- `textWidth`, `fitLine` and `bannerLayout` take a font.
- The binder measures in the bound row's font (`Announce.fontOf`).

**Final.Coins** (font line): a pill number made at runtime takes the screen's first label's font. Both templates carry
`Currency.Amount`, so this path is unused today.

**Final.XPFeed** (font lines)
- `textWidth(text, px, font?)`, with the cache keyed by font, and `fontOf`.
- The binder measures in the template line's font.

## Specs (filtered runs only)

- **On the FinalV5 draft and FinalV4:** `Hud/FinalV5Hud` **12 / 0**, `Hud/GameplayHUDNew` 11 / 0, `Hud/FinalHud` 6 / 0.
- **On FinalV4 (live), after my pushes:** HudMotion 12 / 0, FinalXPFeed 21 / 0, FinalAnnounce 29 / 0, FinalCoins 15 / 0,
  WeaponsFrameSettings 11 / 0, InspectPill 13 / 0, GameplayShowcase 15 / 0, GameplayHUDCards 20 / 0.

`FinalV5Hud.spec` (local copy `after/FinalV5Hud.spec.lua`) drives GameplayHUDNew on script-free copies parked in
ServerStorage, with Step(dt), a fake store and a fake melee source. Its cases:
1. bind: the Slant bar, the pill, the badges, no key hints;
2. M4: a hit and its chunk timing;
3. a second hit inside the hold;
4. M5 regen and D5;
5. the pulse, the map rule and the entrance;
6. M11 on PC, pad and touch;
7. D1 in Duel vs TDM, and the hold released on Destroy;
8. D2 on FinalV5 vs FinalV4;
9. D29: the fonts, including the Server Status boxes;
10. Showcase → `NameToCards`;
11. Reset;
12. FinalV4 unchanged: the pill bar and trail, hints visible, plain keys, no hold.

An `afterEach` removes a failing case's copies.

## Visual check (`captures/`)

**The Edit capture could not be taken.** The Mac's screen was locked (`CGSSessionScreenIsLocked`, the front app was
loginwindow), and `screen_capture` timed out.

What I did instead:
- The preview copy (`code/preview_hud.lua`: StarterGui.HudAPreview, a 1249 × 640 viewport) was bound and stepped in Studio,
  posed at HP 200 → 184 → 180 with the pill 0.45 s into its cooldown.
- I dumped its real boxes, ImageRects and transparencies.
- `code/render_offline.py` composed them with the uploaded pictures and Luckiest Guy, next to the board render.

Output: `offline_parts_vs_board.png`, plus `offline_pill_zoom.png` and `offline_badges_zoom.png`.

Results:
- **Health bar:** the slant, the 0.9 / 0.92 cut, the white chunk and the red tail match the board.
- **The "180":** within 1 px of the board vertically. The 4 px horizontal offset in the render comes from PIL aligning the
  ink plus the stroke; Roblox aligns the advance width, as the board does.
- **Cut dots:** they end exactly at the green edge.
- **F and badges:** both were re-centred after this check (see "Measured").

The preview copy and `_G.HudAPreview` were removed. Nothing is left in StarterGui or ServerStorage.

**Touch layout** (layoutBox at the HealthBar's TouchPosition): the bar sits beside the map card and overlaps nothing (the map,
Top10, the kill feed):

| Screen | Bar box | Gap to the map |
|---|---|---|
| Phone 844 × 390 | x 112–238, y 111–150 | 30 px |
| Phone 932 × 430 | | 34 px |
| Tablet 1024 × 768 | x 119–305, y 228–286 | 11 px |
| Tablet 1180 × 820 | | 12 px |

## Owed / for the lead

1. **At the swap:** nothing extra to set. Every switch is in the draft: HealthBar, QuickPill, the badges, Player hidden,
   `Timer.ClockRoll = false`, `Screen.DuelReland = false`, and the lead's `KeyBar.Hidden = true`.
2. **Existing specs that bind the live template will flip on V5 after the swap, because of piece A.** Pin them to the parked
   FinalV4, as you did for GameplayShowcase, or give them V5 cases:
   - `Hud/GameplayHUDNew`, "(user) the HP bar is Figma's 1042:600 …" (~lines 292–345): `Hp.Native` / `Hp.Width`. The
     Slant Inspect has `Look = "Slant"` and no Native / Width.
   - `Hud/GameplayHUDNew`, "a template without Design binds safely" (~470–539): `Player.Visible` comes back after the map
     closes; `Hp.Native` / `Hp.Width`.
   - `Hud/GameplayHUDNew`, "a Design = "Trythis" template binds safely" (~547–660): the 4 hints Visible and their clicks.
     KeyBar `Hidden` hides them on V5.
   - `Hud/FinalHud` needs a run after the swap. It still finds `Player.Track` and `Timer.RollOld` / `RollNew` (kept in V5);
     the kill feed is above the Player track (E moved KillFeed to the board's spot).
3. **Live checks** (a Duel and a TDM):
   - HP bar: hit chunk, red, regen, number, the ≤ 30 % pulse, the entrance; on a phone, the bar beside the map.
   - F pill with real swings (WeaponController `MeleeChanged`): pop, flash, shade over 0.9 s; RS / R3 on a pad; hidden on
     touch.
   - Badges under the ability cards (Z hidden on a pad); no key hints.
   - The clock changes at once.
   - D1: no re-entrance at a Duel round's respawn (TDM still re-lands).
   - Luckiest Guy layouts: the Server Status row, the XP feed lines, the announcement band words.
   - A real capture vs the board (the Edit capture was blocked by the lock screen).
