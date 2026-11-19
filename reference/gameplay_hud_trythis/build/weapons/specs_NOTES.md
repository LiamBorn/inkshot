# WeaponSlots card row: specs (2026-10-19)

Plan: `../../PLAN.md` §7b (W1-W9, D23-D30). The specs run in Edit mode on the WIP place against:

- the live `StarterGui.UI.GameplayHUDScreen`: Version TrythisCardsV1, GunSlots.SlotStyle = "Cards"
- the plate row parked as `Drafts.GameplayHUDScreen_TrythisPlates`

Local copies are in `code/specs/`. The pulled originals are in `code/specs/before/` (round 1),
`code/specs/before2/` (round 3) and `code/specs/before3/` (round 4). Every push (`code/specs/push_specs*.lua`, from their `.json`) is checksum-guarded both
ways.

## Round 4: bigger cards and faded idle guns (2026-10-20)

Run against Cards 48273 / 2471435761. Two user requests:
- The cards are x1.15: `Cards.Idle` 115 and `HeldSize` 144 (were 100 / 125), badges 29 px (were 25), gaps still 20.
  The right edge stays at 545 and the bottom at 134, so the row's left edge is 131 (was 180) and the name ends at 123
  (x 1461 at 1920).
- The guns on cards that aren't held fade: gun `ImageTransparency = IdleGunFade (0.5) x (1 - Blend)`, shadow
  `1 - (1 - 0.62) x (1 - that)`. That is 0 / 0.62 on the held card and 0.5 / 0.81 on the others.

**Baseline before the spec changes:**
- GameplayHUDCards failed 10 of 19. All ten were the old 100 / 125 / x 180 / 25 px pins, plus the shadow case
  expecting 0.62 on a card that isn't held.
- GameplayHUDNew, TouchLayout and MapHint passed, but measured the cards at the template's Figma Edit-view sizes
  (100 / 125, x 180-545), not where the binder now draws them.

| Spec (Filter) | Passed / failed / skipped | Studio length / checksum now |
|---|---|---|
| Hud/GameplayHUDCards | 20 / 0 / 0 | 66352 / 2294984709 (was 62542 / 175354906) |
| Hud/GameplayHUDNew | 18 / 0 / 0 | 58106 / 1616508675 (was 57498 / 3902285183) |
| CrossPlatform/TouchLayout | 25 / 0 / 0 | 46010 / 579753081 (was 44123 / 890384628) |
| SuperJump/Map/MapHint | 4 / 0 / 0 | 16055 / 1847689703 (was 14131 / 3563021434) |

No bug turned up.

The first run after the update had one failure, in my integration case:
- The case expected the touch spot from Slot1's drawn box, which was still shaking from the refusal earlier in the
  case. The binder uses the layout's left edge, so the case now expects that (131).
- It only showed this run because the detached GunSlots reported an on-screen width (about 230 px) this time; in
  earlier runs it reported none, so there was no shift.

What changed in the specs:
- **GameplayHUDCards:**
  - The sizes come from the module (`IDLE`, `HELD`, `LEFT = 545 - (HELD + 2 x IDLE + 40)`). The pure case pins the
    user's numbers: Idle 115, HeldSize 144, IdleGunFade 0.5, left edge 131 whichever slot is held, the held card's top
    at -10 (it rises 10 px above GunSlots).
  - Springs: 144 / 115, Slot1 at x 131, Slot3 at x 401 when held.
  - Badges are 29 px.
  - Touch spot from the 131 edge: -61 at 553 px and -26 at 231.5 px, with the cards' centre within 0.5 px (+0.02).
  - The reload dip is 3 / 144; flips and their widths are against 115; the name ends at 123.
  - The shadow case checks that the shadow follows the gun's fade.
  - The integration sizes are 144 / 115.
  - **New case (20 cases now):** the idle guns' fade.
    - Held: 0 / 0.62; the others 0.5 / 0.81.
    - Four frames into a switch, both guns are partly faded (0.05-0.45).
    - Every frame the shadow equals `1 - 0.38 x (1 - gun)`.
    - Then slot 2 is solid and slots 1 and 3 are faded.
- **GameplayHUDNew:** the held-gun card branch takes HeldSize / Idle from the module (144 / 115) and the 2 fps case
  takes HeldSize. The plate branch is unchanged (110 / 100).
- **TouchLayout and MapHint:** a new `layoutCards` puts the clone's cards where GameplayHUDNew.Cards draws them at rest
  (`Cards.layout({ HeldSize, Idle, Idle })`, right edge and bottom fixed). MapHint also moves the name 8 px left of
  Slot1, as the binder does. The touch centring then comes from the 131-545 cards, as the binder's does.

## Round 3: the user's HUD fixes (2026-10-19, late)

Run against these scripts, all pushed by the lead:
- Cards 47039 / 3338058829: titles hidden unless GunSlots.ShowTitles; the gun along the diagonal (-42°), lit brighter,
  over a GunShadow.
- Trythis 67917 / 3424375660: the roster rows' RosterScale, `Trythis.rosterScale`.
- StripFeed 55096 / 1068971436: names in FredokaOne by default.

Before any spec change, the five affected specs already passed against the new scripts: GameplayHUDCards 17/0,
StripFeed 15/0, GameplayHUDNew 17/0, HudCues 18/0, TouchLayout 25/0. So the new cases below only add coverage.

| Spec (Filter) | Passed / failed / skipped | Studio length / checksum now |
|---|---|---|
| Hud/GameplayHUDCards | 19 / 0 / 0 (3.1 s) | 62542 / 175354906 (was 56826 / 3199225828) |
| Hud/StripFeed | 16 / 0 / 0 (1.3 s) | 38704 / 3045946658 (was 35477 / 2179878498) |
| Hud/GameplayHUDNew | 18 / 0 / 0 (5.0 s) | 57498 / 3902285183 (was 52172 / 4105603520) |
| Hud/HudCues | 18 / 0 / 0 (0.8 s) | unchanged, 34456 / 2709068288 |
| CrossPlatform/TouchLayout | 25 / 0 / 0 (0.9 s) | 44123 / 890384628 (was 43474 / 1375136989) |

The first run of the new cases had two failures, both in the new checks, not the scripts:
- **StripFeed:** the label scan also caught the template's hidden Kill1 pill row, which is authored in FredokaOne. The
  scan now covers only the feed's own `Strip<n>` rows.
- **GameplayHUDNew:** `rosterScale(9)` is 1.246 on the template, not the quoted 1.243. The spot values now allow 0.01;
  the formula checks stay exact.

No bug turned up.

**Measured roster scale** on the template (pitch 46.80, card 57.40):

| Players a side | Scale |
|---|---|
| 7 or fewer | 1.4 |
| 8 | 1.397 |
| 9 | 1.246 |
| 10 | 1.124 |

What the new cases check:
- **GameplayHUDCards, titles:** `Cards.ShowTitles` is false and the card template has no ShowTitles = true. No card
  shows its title, but the text is set. `GunSlots.ShowTitles = true` shows them in their face's spot (the square face
  50.5 / 91.3 of 100, the held face 108.1 of 125); false hides them again.
- **GameplayHUDCards, gun shadows:**
  - Each mounted gun (a ViewportFrame with a model; guns do mount in Edit mode) has exactly one GunShadow and one gun
    view.
  - The gun has `Cards.GunAmbient` / `GunLight`.
  - The shadow is behind the gun (lower ZIndex), the same size, offset by `Cards.ShadowOffset`, at
    `ShadowTransparency` 0.62, holds a model, and its camera matches the gun's camera.
  - The empty slot has no gun or shadow.
  - The Render boxes follow `Cards.GunSquare` / `GunHeld` (GunSlots attributes win); both lean -42°.
  - A new gun still has one shadow; emptying the slot removes both.
- **GameplayHUDNew (Trythis):**
  - `T.RosterScale` is 1.4.
  - `T.rosterScale(n)` equals `clamp(RosterRoom / ((n - 1) * pitch + card), 1, 1.4)` exactly for n = 1..10. The
    template gives 1.4 at 5, about 1.243 at 9 and about 1.122 at 10; 0 players gives 1.4 and 1000 gives 1.
  - On a 5 v 5 and a 10 v 10 round the rows are at their scale from the first step. After 3 s both rows' inner top
    corners (Ally's right end, Enemy's left end) are where the template has them.
  - A 5 v 5 round filling to 10 v 10 eases down (between the two scales after 3 frames, at the 10 v 10 scale with the
    corners in place 2.5 s later).
  - The new `worldTeams(n)` helper builds the stores; `trythisRig(store?)` takes one (default `world10()`, as before).
- **StripFeed:** `StripFeed.FontName` is "FredokaOne". A new feed's own name labels (Killer / Victim, Text and Shadow)
  are in `fontFace("FredokaOne")` and its Inspect says FredokaOne. With FontName = "Barlow" (restored afterwards) they
  are Barlow ExtraBold Italic. The same row's width differs between the two fonts by exactly the names' measured
  widths, so the layout measures in its font.
- **TouchLayout:** `withLiveTouchHud` counts the Trythis roster rows at their RosterScale size. HudGeometry leaves
  UIScale out, so a row grown x1.4 (empty round) now counts x1.4 bigger, about its centre, on the thrown-away copy. It
  still passes.

## Results (rounds 1-2)

Run 2 is the current one: Cards 43397 / 3111310304 (touch centring, the swap reads this frame's gun and skin, the
new gun boxes), GameplayHUDNew 89897 / 3116460032.

| Spec (Filter) | Run 1 (Cards 42577) | Run 2 (Cards 43397) | Studio length / checksum now |
|---|---|---|---|
| Hud/GameplayHUDCards (new) | 15 / 0 / 0, 32.6 s | 17 / 0 / 0, 7.6 s | 56826 / 3199225828 |
| Hud/GameplayHUDNew | 17 / 0 / 0, 23.5 s | 17 / 0 / 0, 8.5 s | 52172 / 4105603520 (was 48035 / 2097708622) |
| CrossPlatform/TouchLayout | 25 / 0 / 0, 1.1 s | 25 / 0 / 0, 0.5 s | 43474 / 1375136989 (was 41339 / 812030938) |
| SuperJump/Map/MapHint | 4 / 0 / 0, 0.25 s | 4 / 0 / 0, 0.13 s | 14131 / 3563021434 (was 11818 / 3717104462) |

Counts are passed / failed / skipped. No bug turned up in Cards or GameplayHUDNew.

**Live (the lead's match playtest on Tidewater, same evening):** these all worked:
- the switch
- the reload fill and the end pop
- the gamepad arrows
- touch centring (0.3 px off centre)
- the respawn

## Hud/GameplayHUDCards.spec (new; 17 cases in round 2, 19 since round 3)

How it is set up:
- It works on detached, script-free copies of the card template: the live one once its GunSlots says
  `SlotStyle = "Cards"`, else `Drafts.GameplayHUDScreen_TrythisCards`.
- `Cards.new` is bound directly with:
  - a fake store entry;
  - a fake HudMotion: `Since` returns nil (at rest) unless a case sets a beat; `Inspect` gives the Reland cue;
  - a recording lib that uses the real tiers (`GameplayHUDNew.tierOf`, from ItemRarity), names, keys
    (`KeyHints.text`) and `GameplayHUDNew.TouchSlots`;
  - a fake `Input.SlotPressed` signal.
- A detached GunSlots has no AbsoluteSize, so for touch sizes the spec can pass a stand-in root (`sizedRoot`). Every
  member is the real frame's except AbsoluteSize. That works because Cards only reads its root's attributes, children,
  Position and AbsoluteSize, and writes its Position.
- The last case binds the row through `GameplayHUDNew.new` on a real Store.
- `afterEach` destroys whatever a failed case left behind.

Geometry is checked in GunSlots design px (553 x 134). The tolerance is 0.02 px, because the binder skips any write
smaller than 1e-5 of a scale.

| # | Case | What it checks |
|---|---|---|
| 1 | The card template | GunSlots is the Figma box (1338, 882, 553 x 134 at 1920 x 1080) with SlotStyle Cards. Every card part is there (faces' gradients, BandFill, Sheen, Flash, Render, Title, Badge). There is no Numbers row, and WeaponName stays. The drawn tiers are Common / Uncommon / Rare in `Cards.Tiers`' colours. Every anchor under GunSlots is 0.5. |
| 2 | Pure helpers | `layout`: right edge 545, bottom 134, 20 px gaps, x 180 for any held slot. `pop` / `bump`: peaks and ends. `shake` stays inside its decaying ±3 px. `badgeText`: LEFT / UP / RIGHT / DOWN become arrows. `titleOf`. `reveal`: the soft edge, with increasing keypoint times. `paint` matches `Cards.Tiers`, and an unknown tier gets Common. Every TierOrder tier has a face. |
| 3 | Binds only a card row | `Cards.new` returns nil without SlotStyle, or without Slot3. GameplayHUDNew on the parked plate template reports SlotStyle "Plates" (the rollback). |
| 4 | W2 springs | The held card is 125 and the others 100: Slot1 at x 180, right edge 545, bottom 134, 20 px apart. Through a 1 → 3 switch, every frame keeps the right edge at 545 and every bottom at 134 (the selection pop grows up from the bottom), with no overshoot. It ends at 100 / 100 / 125 with Slot3 at x 420. |
| 5 | W2 faces | After 7 frames (0.117 s) the square face still shows; after 8 frames (0.133 s) only the framed face shows, at its authored transparency, with its pose at 1. Halfway through a switch both faces show and the frame unfolds between x0.92 and x1. The old held card folds back to its square face. |
| 6 | D23 paint | InkAK Common, InkSniper Epic, InkRPG Legendary, InkShotgun Rare, InkBurstRifle Uncommon (ItemRarity and Inspect agree). On each card: the square and held band, light, bottom and pattern gradients, pattern alpha, title shadow and title outline all use that tier's colours. |
| 7 | D24 titles | The skin's DisplayName in capitals: the first ItemCatalog skin of InkAK. With `"Default"` or `""` the gun's name (`GameplayHUDNew.itemName`) is used. Both the Text and Shadow labels show it. A new skin on a shown card flips the title in. |
| 8 | W9 badges | Keyboard shows 1 / 2 / 3 (25 px). On gamepad the badge flips in 0.22 s (the old key until halfway), then shows ◀ ▲ ▶. Touch hides the badges and the name and puts GunSlots at the touch spot (on a detached copy, TouchSlots itself). Back on keyboard, the home position, badges and name return. |
| 9 | W9 touch centring | (Run 2.) Using the stand-in root, with slot 1 or slot 3 held, GunSlots is at `{0.5, -86}, {0.925, 0}` when 553 px wide (1920 x 1080) and at `{0.5, -36}` when 231.5 px wide (the lead's smoke value). The cards' centre, measured from their own boxes, lands within 0.5 px of TouchSlots, and keyboard brings the row home. |
| 10 | W6 refusals | Pressing an empty slot: the error sound, a red square-face flash (< 0.7 transparency) and a red badge gloss on that card only. A shake of 0.5-3 px that settles back to rest, with the flash gone after 0.35 s. The held slot and a slot with a gun do nothing. Splatted, any switch is refused. A tap acts `Slot(2)` and is checked the same way. The input signal refuses too, and is disconnected by Destroy. |
| 11 | W4 reload | BandFill shows at 0.05 transparency on the held card only. Its reveal is at about half the band at 0.5 s and nearly full at 0.95 s. The gun dips 3 px. At the end the band flashes, the card pops (peak x1.03-1.04), and everything returns to rest. |
| 12 | W5 flip | A new gun on a shown card shrinks the width (\|cos\|) while the height stays. The old gun shows at 0.117 s and the new one at 0.167 s, with its tier and title. It pops to x1.08 and is back to 100 px. The other cards don't move. `Reset` draws the next entry at once, without a flip. |
| 13 | W5 gun then skin | (Run 2.) InkRPG goes into slot 2 and its skin (the first ItemCatalog InkRPG skin, Grid Runner) arrives one frame later. The card flips exactly once, nearly edge-on halfway. After the swap it shows InkRPG, the skin, Legendary and "GRID RUNNER" at 100 px wide. Before Cards 43397 this flipped twice. |
| 14 | W1 / W7 landing | On the beat, card 1 shows at 0.05 s while 2 and 3 wait, and it rises from 36 px. Cards show in order. Peaks: card x1.12, held frame x1.04, badge x1.2; badges wait 0.1 s. The name waits (alpha 0, x1.5) and is stamped and fully shown by 0.7 s. On a respawn (Reland) the timing runs at x0.6 (card 2 is already in at 0.05 s) and the name doesn't stamp again. With no cue the Beat is `math.huge`. |
| 15 | W8 sheen | Over 3.2 s the Epic and Legendary faces sheen in 30-42 frames, left to right; the Common held face never does. |
| 16 | The name | The text ends 8 px left of Slot1 on the bottom line: 172 px of GunSlots, which is x 1510 at 1920. The glow bars' HudSweep is fully opaque at rest, and every state's labels are right-aligned. The WeaponName subtree has the same look as the plate template's on every property checked (Bar images and colours, fonts, sizes, colours, UIStrokes, UIGradients, positions), and the same px size (525 x 36.2). |
| 17 | Through GameplayHUDNew | On a real Store with HudMotion Intro, `Inspect().SlotStyle` is "Cards" and Slots is the cards' Inspect. The skin title works through the Store. The real name states show the held gun's tier at its authored TextTransparency, 8 px left of Slot1. A switch to InkRPG gives a Legendary name and sizes 100 / 100 / 125. `:SlotPressed` while splatted and `:SlotRefused` flash the card. A tap calls `Slot(2)`. Touch puts the row at the touch spot and hides the badges and name. Destroy leaves no HudNewRuntime parts. |

## The three old specs: plates unchanged, cards when `GunSlots.SlotStyle = "Cards"`

### Hud/GameplayHUDNew.spec

`template()` still gives the parked `Drafts.GameplayHUDScreen_HUDNew`, which has plates, so the first describe keeps
testing plates. The Trythis describe tests the live card template. Changes:

- **Parts list:** the plate checks (`GunSlots.Numbers.Num3`) run only without SlotStyle. A card row instead needs
  Slot3's face band, BandFill, title and badge key, and must have no Numbers.
- **Held gun case:** the held size is 110 for plates and 125 for cards. The cards' right edge is 545 / 553, and each
  badge sits above its faces; the plates keep the Numbers ZIndex check.
- **2 fps case:** the held size is 125 on a card row.
- **Touch:**
  - Plates must still be at TouchSlots exactly.
  - A card row must be at TouchSlots shifted left by the cards' centre's distance from the box's centre, at the box's
    on-screen width (run 2).
  - The plates' numbers or the cards' badges must hide (a check added, none removed).
- **Trythis parts:** a card row adds each card's parts and requires no Numbers.
- **Trythis 1920 x 1080 case:** a card row's GunSlots must be the Figma box (1338, 882, 553 x 134), clear of KeyBar
  (y 1029) and Abilities (x ≤ 1173.5). It is skipped in the "kept live parts don't move" loop. This was the old check
  the swap broke: the plate GunSlots box is at 1218.7, 883.5.

### CrossPlatform/TouchLayout.spec

`withLiveTouchHud` now counts a card row as `GunSlots.Slot1-3` instead of the GunSlots box. `HudGeometry.bounds`
counts hidden parts, so the box included the weapon name, which hangs 362 px left of the cards and is hidden on touch.

In run 2 it also hands the body a `place(size)` hook. On each screen the hook moves the box left of TouchSlots so the
cards are centred, the way Cards.Step does at that screen's box width. The EMOTE / BOARD / MELEE / SLIDE case
(`TouchConfig.HudExtras` is true) calls it before checking that screen.

A plate row still counts the GunSlots box.

### SuperJump/Map/MapHint.spec

A card row is laid out as GameplayHUDNew.Cards does it:

- PC: `bounds(GunSlots)`, the cards and the name.
- Touch: the union of the three cards, with the box moved left of `GameplayHUDNew.TouchSlots` so the cards are
  centred (run 2).

The plate branch is unchanged.

## Left / observations (not failures)

- **Old touch spot in MapHint:** `GameplayNew.TouchSlots` is (0.533, 0.92) but `GameplayHUDNew.TouchSlots` is
  (0.5, 0.925). MapHint's plate branch still uses the former for any GunSlots row, including the parked
  GameplayHUDNew plates. I left it as it was so the plate check doesn't change.
- **Name frame vs ability row:** the WeaponName frame (525 px, x 976-1501) overlaps the ability row's box
  (x 718-1173) in the card template. The plate template's frame overlapped too (x 909-1434). The text is right-aligned
  and short, so nothing touches visually; only a name about 500 px long would.
- **Fixed in Cards 43397:**
  - The row used to sit about 86 design px right of centre on touch. The lead's fix centres the cards; live it is
    0.3 px off.
  - A skin landing a frame after its gun used to flip the card twice.
- **Studio gotcha:** in run 1, each `execute_luau` call that started a run (everything inside `task.spawn`)
  returned "Target is not reachable", but the run finished. Read the result attribute afterwards. In run 2 the call
  returned normally. The temporary `ServerStorage.DevTools.WeaponSlotsSpecRun` attribute was cleared after each run.
- **Not covered by these specs:**
  - the 3D gun render's look;
  - the glow fit on a laid-out screen (detached copies have no AbsoluteSize);
  - HudKeycaps / HudCues / the full suite.
