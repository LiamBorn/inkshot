# Missions in Roblox: look, motion and scaling plan

2026-11-03 · plan only, nothing in the game has changed. The Figma frame gained the FinalSettings texturing (§5c, §5d), then **all 20 ★ picks** (see "★ picks applied" below).
**2026-11-04: your new frame FinalChallanges `1598:407` replaces Challenges as the plan's design**, exactly as you made it (see "FinalChallenges reimported" below). The videos and every number now come from it.
**2026-11-04, later: a click's splat now starts at the left end of the bar you clicked**, not its middle (see "Click splats on the left" below).
**2026-11-04, later still: a selected button wears its splat** (mouse over it, or the pad's focus), and **every Challenges bar has a CLAIM** (see "Selection splats and a CLAIM on every bar" below).
**2026-11-04, latest: each CLAIM stays hidden until its mission is done, then it pops up** (M11). This replaces the dark "non-selected" CLAIM. See "CLAIM pops up when a mission is done" below.
**2026-11-04, newest: a button's splat appears only when you click it, in the button's own colour.** Hover and pad focus show no ink. See "Splats only on click, in the button's colour" below.
**2026-11-04, last: the splat you drew on CLAIM also appears only when CLAIM is clicked** (hidden at rest in Figma too). See "CLAIM's splat only on click" below.
**2026-11-04, after that: CLAIM buttons get a splat while selected** (mouse over / gamepad focus), the one exception to click-only. See "CLAIM's selected splat" below.
**2026-11-04, then: the Special Challenges bars are green** like the Daily ones (in Figma too). See "Special Challenges bars green" below.

**Plan page:** https://claude.ai/artifact/EcG9VqqxCKZUcM5JGvz1BJ (private; the videos and stills are published with it).

**Figma** (Splatoon UI `6bTQxv11dp3IMSu63qjgwm` → InkShot):
- **FinalChallanges** `1598:407` (your layer name), **the Missions design since 2026-11-04**, at (−10759, 11337), left of the earlier frame. Its board is the `Base Color` rect (1920 × 1080).
- Challenges `1572:2115`, the frame this plan started from (11-03), next to your purple Store copy `1572:2445`. Kept as it is; the plan no longer reads it.
- The original Mamba recreation it came from, `Mamba Missions` `1457:401`, is untouched.

**What you asked (2026-11-03):** "create me a detailed plan including videos for Missions … Before creating the plan of how
it'll look use the same texturing that you did for settings and add it to 'Missions' 1. Make sure all the buttons are
Tweened, have animations, and have effects 2. Make sure everything is scaled for PC, Console, and Mobile devices 3. Make
sure you use the same texturing that you used for settings".

**Motion reference:** no new recording came with this ask. Missions is the same Mamba menu family as Settings, so the plan
reuses your Mamba recording (copied to `source/motion_reference.mov`) and measures its Rank screen's card and row stagger
(`source/frames/rank_cards_4.8-5.8s.jpg`), the closest thing in it to a list of challenge cards.

**Videos** (`videos/`, 1920 × 1080 at 30 fps, rendered from `preview/` with the real Figma art and FredokaOne, the font
Fredoka becomes in Roblox):

| Video | What it shows |
|---|---|
| `tour.mp4` (12.6 s) | Lobby → PASS tab → your SPAWN wipe → the screen drops in → hover rows and CLAIM → REWARDS ⇄ CHALLENGES → BACK closes |
| `tour_halfspeed.mp4` (25.2 s) | The same tour at half speed, to study the motion |
| `claim.mp4` (16.8 s) | CLAIM: burst, gems and coins fly to the counters, the ring fills to 19/19, 3 Rewards Claimable!, SPECIAL 1/3 · RESET → SURE? → the unfinished rows flip to new ones · a third press shakes (E5) · the timers roll · a REWARDS tier claimed · "+" shows "Soon!" (D16) |
| `console.mp4` (13.8 s) | TV safe area (92 %), A on PASS, the focus ring on CLAIM, D-pad, A claims, LB / RB tabs, X X reset, B closes |
| `phone.mp4` (15.6 s) | The phone touch layout: tap PASS, tap CLAIM, swipe to scroll, tabs, RESET, BACK |
| `scaling.mp4` (15.2 s) | The same screen on PC 16:9, ultrawide 21:9, tablet 4:3, phone 19.5:9 and TV |

Every number in this plan is the value the videos use. The videos show the ★ choices of §8.

## FinalChallenges reimported (2026-11-04, the user: "Look at the new Missions Design within Figma and reimport it into the plan its labeled as 'FinalChallenges' … All your going to be doing is just replacing the current Figma Design with the new one … Make sure to keep all the designs as is")

Your frame was **not edited**. Two temporary export frames were made off-canvas and deleted in the same pass. The preview
now draws FinalChallanges position for position: `page/stills/figma_vs_preview.jpg` puts your frame and the preview side by
side. The plan keeps every motion, effect and decision. The new parts of your design get motion of their own (I11, D22),
and the board note is D21.

**What your new frame changes** (measured from its `Base Color` corner, compared with the 11-03 plan):

| Part | Before (Challenges) | FinalChallanges |
|---|---|---|
| Background | `Background (Art)`, the picture from the reference video | `Base Color` #FFC85C + `Pattern` (the recolourable menu pattern: an alpha mask over `Pattern Shade`, bound to `Pattern/Shade`) |
| Fine halftone on the Reward Panel | 10 % in its top-right corner | **removed** (only the two tab halftones remain; §5c) |
| DAILY, RESET | flush with the screen's left edge (x −1 / 0) | **inset 27 px** (x 26.3 / 27); the DAILY splat moved with it (centre 34, 781) |
| CHALLENGES tab | x 1231 | **x 1244** (13 px right), its splat with it (centre 1252, 129) |
| Corner splats | top left on the panel's edge (372, 150); bottom left on the panel's border (518, 930); bottom right under the last card (1748, 1046, 190) | **all four round the card list**: top left (674.7, 252.7, 190), top right (1650, 246, 130, unchanged), bottom right (1806.5, 981, 159 × 150, 28.6°), bottom left (675.5, 983.5, 120) |
| CLAIM button | the banner and label | **a new splat on top of its left end** (`Splat Bottom Right` `1598:734`: 59.9 × 57.1, 29.2°, centre 2.8 / 28.1 px into the button) |
| Claimable card's chips | 10 gems at 1512, 250 coins at 1589 | **moved 39 px left** (1479 / 1550) to make room for the CLAIM splat |
| Roblox top bar, Reference, Screen Mask | drawn / hidden / a 1920 × 1080 mask | **removed**: the group is now 1922 × 1106, because the Reward Panel's art reaches 2 px left, 5 px up and 21 px down past the board (D21) |

**Unchanged:** every card, title, bar, count and reward amount (your copy of the ★ picks), the Koi Crate ring and 18/19,
the tags, BACK, the coins and gems, the hidden `Claimed (state)` and `Sure (state)`, and the tab halftones.

**Motion for the new parts (added to §5):**
- **I11, the CLAIM splat** (★ D22): it lands when its button pops in (0.04 s after, Stamp preset at the ink's quarter
  speed, 4 droplets). It rides the button's hover and press because it is part of the button. When you claim, it dries away
  (×0.85 + fade, 0.30 s Quad In) as the button turns ✓ CLAIMED. Every CLAIM carries it, the REWARDS tiers' too.
- **The background** arrives with the SPAWN wipe like before. It stays still: no pattern drift, since the reference never idles.
- **DAILY / RESET** still slide in from the left (M1). They now stop 27 px from the edge, as in your frame. On a TV they
  are no longer stretched to the screen edge.
- **The moved corner splats** stay static and arrive with the screen. On 21:9 all four travel with the centred list,
  because they now frame it.

**Kept from before this round:** `videos/v2_picks_old_frame/` and `page/stills_v2_old_frame/` (the picks on the old
Challenges frame). `videos/v1_before_picks/` is the first round.

## Click splats on the left (2026-11-04, the user: "When a user clicks on the one of the buttons please make it so that the splat appears not in the middle but on the left side of the bars")

*Changed later on 11-04: a click now lands the button's own splat, in the button's colour (see "Splats only on click, in the
button's colour" above). It still starts at the left end; what follows records the ink burst it replaced.*

When you click a bar-shaped button, its ink splat (I3) now bursts from the bar's **left end**, not its middle: REWARDS,
CHALLENGES, DAILY, RESET (also SURE? and the used-RESET flick), BACK and CLAIM (with its dot, I5). This follows your
selected-tab splats and the CLAIM splat, which also sit at the left ends of their bars.
- **Where:** just inside the left edge (12 % of the bar's height in) at mid-height, behind the button, so it splashes out
  of the bar's left end. The droplets fly from that point.
- **Size:** from the bar's height, not its width: about 1.5 × the height (sub tabs 112 px, DAILY 130, RESET 101–126,
  BACK 144, CLAIM 95). A wide bar no longer gets a wide splat in its middle.
- **Unchanged:** the motion (×0.35 → 1, then ×1.12 and fades, at the ink's quarter speed), the colours (green, red for
  BACK / RESET), the drop counts, the press squash (M3) and the hover flicks (I4, not clicks). The small square "+" tiles
  keep a centred splat because they aren't bars.
- **Switch:** `MissionsMotion.ClickSplatSide = "Left"` ("Center" brings back the middle; D23). Preview: `MS.CLICK.left`.
  `page/stills/click_splats.jpg` shows every bar clicked at once: middle before, left end now.
- **Roblox:** the Press burst's ImageLabel sits in a holder under the button with `AnchorPoint (0.5, 0.5)`,
  `Position = UDim2.new(0, 0.12 * h, 0.5, 0)` and `Size = UDim2.fromOffset(1.5 * h, 1.5 * h)` (h = the button's
  AbsoluteSize.Y), behind the button's art.
- **Re-rendered:** tour, tour_halfspeed, claim, console and phone (scaling has no clicks). Kept from before:
  `videos/v3_centred_clicks/` and `page/stills_v3_centred_clicks/`.

## Special Challenges bars green (2026-11-04, the user: "The progression bars within 'Special Challenges' have it be the same color as the ones in 'Daily Challenges'. So replace the yellow with green")

- **Figma, FinalChallanges `1598:407`:** the two Special bars' `Fill` layers now carry the Daily bars' gradient, copied from `1598:641`: #AEFFBB → #49F365, with no effects. The gold #FFDFA0 → #FFC24A is gone.
  - `1598:584`: Complete 3 Daily Challenges.
  - `1598:595`: Complete All 3 Weekly Quests.
  - Nothing else moved.
- **Preview:** the two SPECIAL rows use the green fill. They fill and count exactly like the Daily rows, including SPECIAL's 0/3 → 1/3 after a claim (M6).
- **Unchanged:**
  - the SPECIAL CHALLENGES tag;
  - the REWARDS tab's tier bars (the gold stand-in until you design that tab, D6);
  - the ring.
- **Roblox:** the Special rows' Fill frame gets the same UIGradient as the Daily rows (one shared green).
- **Re-rendered:** all six videos and the stills that show the Special rows. Kept from before: `videos/v9_gold_special/` and `page/stills_v9_gold_special/`.

## CLAIM's selected splat (2026-11-04, the user: "Make it so that the 'Claim' buttons get a splat effect when selected")

"Selected" here means what the plan page means: the mouse is over the button on PC, or the gamepad's focus is on it.
- **Selected:** a green splat lands behind CLAIM's left end and stays while CLAIM is selected. It is the selection splat:
  - 1.43 × the button's height, 7.5 % in, turned −9°, behind its art;
  - it lands with the Stamp and 3 drops;
  - it dries (×0.85 + fade, 0.20 s Quad In) when the mouse leaves or the focus moves on.
- **Clicked:** the splat you drew on CLAIM still waits for the click. It lands on top with 10 drops, and as CLAIM turns ✓ CLAIMED, both splats dry.
- **Only CLAIM:** every other button stays click-only (D24). Hidden and claimed CLAIMs can't be selected.
- **Gamepad:** the focus ring starts on the first CLAIM (D12), so on a pad that CLAIM wears its splat as soon as the screen opens.
- **Touch:** phones and tablets have no selected state; a tap shows the click splat.
- **Roblox:** the selection splat ImageLabel under CLAIM's art lands on `MouseEnter` / `SelectionGained` (UIScale 1.6 → 0.96 → 1 + Rotation) and dries on `MouseLeave` / `SelectionLost`.
- **Switch:** `MissionsMotion.ClaimSelectSplat = true`; `false` makes CLAIM click-only like the rest. Preview: `MS.CLAIMSELECT.on`.
- **Still:** `page/stills/claim_selected.jpg` shows CLAIM at rest, selected by the mouse, selected by the pad, and clicked.
- **Videos:** tour, tour_halfspeed, claim and console were re-rendered; phone and scaling have no hover or focus. Kept from before: `videos/v8_claim_click_only/` and `page/stills_v8_claim_click_only/`.

## CLAIM's splat only on click (2026-11-04, the user, asked whether CLAIM's own drawn splat should also wait for a click: "The splat should only appear when clicked")

- **At rest, CLAIM has no splat.** That covers opening the screen, switching tabs, and CLAIM popping up when a mission is done (M11), where the splat no longer lands with it.
- **On click:** the splat you drew (`Splat Bottom Right`) lands at CLAIM's left end with 10 green drops. Then, as CLAIM turns ✓ CLAIMED, it takes CLAIMED's #1B1B1B and dries (×0.85 + fade, 0.30 s Quad In, from +0.30). That's the same click splat as every other button (D24 / D26), in CLAIM's green.
- **Figma, FinalChallanges `1598:407`:** `Splat Bottom Right` is hidden (still in the file, as the click state) in all 8 ClaimButtons: `1598:734` on the finished bar, and `1623:51`, `1623:64`, `1623:77`, `1623:90`, `1623:103`, `1623:116`, `1623:129` in the hidden ones. Nothing else moved.
- **Unchanged:** the open tabs' splats (the selected tab's marker, from Settings) and the four corner splats.
- **Roblox:** the CLAIM splat ImageLabel starts with ImageTransparency 1. `Activated` shows it (UIScale landing 1.6 → 0.96 → 1), and the claim dries it.
- **Switch:** `MissionsMotion.ClaimSplat = "OnClick"`. `"Rest"` puts it back on the button at rest, landing with it (D22 before). Preview: `MS.CLAIMSPLAT.rest`.
- **Re-rendered:** all six videos and the stills. Kept from before: `videos/v7_claim_splat_drawn/` and `page/stills_v7_claim_splat_drawn/`.

## Splats only on click, in the button's colour (2026-11-04, the user: "Have the splat on the left of the buttons only appear when a user click on it, and make the splat match the same color as the Button")

**What changed:**
- **Hover and pad focus show no ink.**
  - A hovered or focused button still grows 5 % and its glow brightens (M4), and the pad's focus ring still glides (E9).
  - The selection splat no longer lands on hover or focus.
  - Focused cards no longer flick drops.
- **A click lands the button's splat at its left end.**
  - It's the same Map Voting splat: 1.43 × the button's height, 7.5 % of its height in, at mid-height, turned 9°, behind its art.
  - It lands with the kit's Stamp (×1.6 → 0.96 → 1, at the ink's quarter speed) and 6 droplets, holds 0.35 s, then dries (×0.85 + fade, 0.20 s Quad In).
  - The "+" squares wear theirs centred.
- **One splat per click:** the old ink burst (I3) and CLAIM's burst and dot (I5) are folded into it, so two splats never stack.
- **The splat is the button's colour**, read from each button's Figma art. It takes the colour the button shows once clicked:

| Button | Its colour | Its click splat |
|---|---|---|
| CLAIM | #49F365 | The splat you drew on CLAIM lands with 10 drops (it's hidden at rest since the last 11-04 change). As CLAIM turns ✓ CLAIMED, the splat takes CLAIMED's #1B1B1B while it dries |
| DAILY, the open tab | #49F365 | Its selected-tab splat lands again |
| REWARDS / CHALLENGES, closed | #262626, green once opened | It opens green, and the selected-tab splat lands on it (I2) |
| RESET | #262626 | The first press turns it red (SURE?), so that splat is #FF3D5E. The confirm press and the used-up press are #262626, which is quiet on the dark panel |
| BACK | #FF3D5E | Red, then the screen closes and its ink dries (I10) |
| "+" coins | #FCC604 | Yellow, centred |
| "+" gems | #2E95FA | Blue, centred |

- **Unchanged:**
  - your drawn splats on the open tabs and the corners (CLAIM's now waits for a click too, see above);
  - the left-end spot (D23);
  - the press squash (M3);
  - the droplet budget.
- **Touch:** taps never had a hover; a tap lands the same coloured splat.
- **Roblox:**
  - The splat is the same ImageLabel child under each button's art (ZIndex −1).
  - It shows on `Activated` (mouse, touch or the pad's A / B / X / LB / RB), with `ImageColor3` = the button's colour (tweened along when the click changes the button).
  - It lands with UIScale 1.6 → 0.96 → 1 plus Rotation, holds 0.35 s, then goes to UIScale 0.85 and ImageTransparency 1 (0.20 s Quad In).
  - Nothing happens on `MouseEnter` / `SelectionGained`.
- **Switches:**
  - `MissionsMotion.SelectSplat = "Click"`; `"Hover"` is the earlier 11-04 look.
  - `ClickBurst = false`; `true` adds the ink burst back on top.
  - Preview: `MS.SELECT.mode`, `MS.CLICK.burst`, and the colours in `MS.BC`.
- **Stills:**
  - `page/stills/click_colors.jpg`: hover and click, before and now.
  - `page/stills/click_colors_strip.jpg`: each button's click splat next to its colour.
- **Videos:** tour, tour_halfspeed, claim, console and phone were re-rendered; scaling has no hover or clicks. Kept from before: `videos/v6_hover_splats/` and `page/stills_v6_hover_splats/`.

## CLAIM pops up when a mission is done (2026-11-04, the user: "Keep the Claims hidden until the missions are completed, when a mission is done then the 'Claim' will pop up")

**What changed:** a bar whose mission isn't done shows **no CLAIM**. Its reward chips sit at the right end of the bar,
where you first drew them. When the mission is done, CLAIM pops up on that bar.
- **Replaces:** the dark "non-selected" CLAIM (#151515, grey label) and its shake, which were tried earlier on 11-04.
- **Unchanged:** the finished bar's green CLAIM, its splat (I11), its selection splat (D24) and the claim itself (M6).

**M11: a mission is done while the screen is open** (times from that moment):

| When | What | Tween |
|---|---|---|
| +0.00 | the bar fills to the end, the count counts up | Size.X → 1, 0.30 Cubic Out |
| +0.30 | the chips slide left to make room (to the finished bar's spots) | Position, 0.22 Cubic Out |
| +0.36 | the green ready stripe grows | ScaleY 0 → 1, 0.15 Cubic Out |
| +0.38 | **CLAIM pops up** | Visible; UIScale 0 → 1, 0.28 Back Out (overshoots to about 1.1); GroupTransparency 1 → 0, 0.12 Quad Out |
| ~~+0.42~~ | ~~its splat lands (I11)~~: since the last 11-04 change CLAIM pops up without it; the splat waits for a click | — |

- After that it is live: hover or focus selects it (D24), and a click claims it (M6).
- The **"Rewards Claimable!"** tag doesn't change. It counts track tiers, and only a CLAIM press moves the track.

**Everywhere else:**
- **Opening the screen or switching tabs:** a finished bar's CLAIM pops up from nothing with the cards (UIScale 0 → 1,
  0.28 Back Out; it was 0.6 → 1, 0.22).
- **A mission done during a match:** its CLAIM is simply there when the screen next opens (M1 pops it in).
- **RESET (D4):** redraws only unfinished bars. A bar that finished keeps its CLAIM; the preview now picks the bars at the
  press.
- **Gamepad:** a hidden CLAIM can't take focus. The D-pad goes to the next CLAIM that's up, or to the card.
- **Touch:** the same pop-up. The chips sit right-aligned at the bar's end and slide left when CLAIM appears.
- **Titles:** each title is fitted to the room it has once CLAIM is up, so it never needs to shrink mid-animation.

**Roblox:**
- Each bar's `ClaimButton` is built hidden (Visible = false, UIScale 0).
- `MissionsMotion.PopClaim(card)` plays M11 when that bar's quest turns claimable.
- The chips sit in one `Rewards` frame. Its Position tweens between two Figma spots, kept as `OpenX` / `ReadyX` attributes.
- **Switch:** `MissionsMotion.ClaimReveal = "PopUp"`. Setting it to `"Dark"` brings back the dark CLAIM from earlier on 11-04.

**Figma, FinalChallanges `1598:407`:**
- **The 7 extra ClaimButtons are hidden:** `1623:41`, `1623:54`, `1623:67`, `1623:80`, `1623:93`, `1623:106`, `1623:119`.
  Each now holds the green look (Banner, Label and Splat shown inside), so un-hiding one shows a finished bar's CLAIM.
- **Deleted:** all 8 `Non Selected (state)` layers, including `1623:40` in the finished bar's ClaimButton.
- **Chips:** the unfinished bars' chips are back at your original spots:
  - the first SPECIAL bar: coin at x 1717;
  - the second SPECIAL bar: gem 1648, coin 1735;
  - the daily bars: gems 1655, coins 1726.
- The finished bar keeps gems 1479 and coins 1550, left of its CLAIM.

**Preview:** `ui.complete(t, row)` plays M11; `BOARD.chipPos` holds the open spots and `chipPosReady` the spots once CLAIM
is up. The claim video shows M11 at 5.0 s, on the HEAD-HIT bar going 4/5 → 5/5, then hovers the new CLAIM.

**Still:** `page/stills/claim_popup.jpg` shows that bar finishing, frame by frame.

**Videos:** all six were re-rendered. Kept from before: `videos/v5_dark_claims/` and `page/stills_v5_dark_claims/`.

## Selection splats and a CLAIM on every bar (2026-11-04, the user: "Have the Splat UI show when a button is selected", then "Then add the 'Claim' button on all the other 'Challenges' bars please make sure there is a selected and non selected 'Claim' button")

**Selection splats (D24).** *Changed later on 11-04: the splat now appears only when the button is clicked, in the button's
colour (see "Splats only on click, in the button's colour" above). This part records the hover look (`SelectSplat = "Hover"`).*
A selected button wears the Map Voting splat at its left end, like the open tab's splat.
Selected means the mouse is over it on PC, or the gamepad's focus is on it.
- **Where and size:** 1.43 × the button's height, 7.5 % of its height in, at mid-height, turned 9°, behind the button's
  art. It is the button's own child, so it grows and squashes with it.
- **Motion:** it lands as the button is selected (the kit's Stamp preset at the ink's quarter speed: ×1.6 → 0.96 → 1,
  3 droplets). It stays while the button is selected and dries when the selection moves on (×0.85 + fade, 0.20 s Quad In).
- **Colours:** green on REWARDS / CHALLENGES and CLAIM, red on BACK and RESET. The "+" squares wear theirs centred, gold
  or blue.
- **Skipped:** buttons that already wear a splat (the open tab, DAILY), and CLAIMs that are hidden because the bar isn't done.
- **Touch:** there is no selected state on a phone or tablet, so a tap shows the click splat at the left end (I3).
- **Hover drops:** the selection splat's landing drops replace the old hover flick from the middle (I4). Cards that the
  pad focuses still just flick, since they aren't buttons.
- **Switch:** `MissionsMotion.SelectSplat = true`. Preview: `MS.SELECT.on`. Still: `page/stills/select_splats.jpg`.
- **Roblox:** one ImageLabel child of each button, under its art (ZIndex −1). It is shown on `MouseEnter` /
  `SelectionGained`: a UIScale landing tween (1.6 → 0.96 → 1) plus Rotation. It dries on `MouseLeave` / `SelectionLost`
  (UIScale → 0.85, ImageTransparency → 1, 0.20 s Quad In).

**A CLAIM on every Challenges bar (D25).** *Changed later on 11-04: a bar that isn't done now hides its CLAIM, which pops
up when the mission is done (see "CLAIM pops up when a mission is done" above). This part records the dark look tried first.*
All 8 bars now have a CLAIM: the 2 SPECIAL and the 6 DAILY bars. Each comes in two looks:
- **Selected (the challenge is done):** your green CLAIM, with its splat (I11), its green glow and the bar's green ready
  stripe. It reacts to hover and focus (M4 + its selection splat) and claims (M6).
- **Non-selected (not done yet):** the same rough shape in #151515 (the bars' track colour) with a grey #9A9A9A label.
  It has no splat, no glow and no stripe, and it doesn't grow or splat on hover or focus. A click squashes it and shakes
  it (±6 px, 3 swings, 0.25 s) with 2 grey drops from its left end, and nothing is paid.
- **Claimed:** ✓ CLAIMED, as before.
- **Becoming selected (M11, new):** when a bar finishes while the screen is open, its CLAIM cross-fades dark → green
  (0.15 s), pops (UIScale 1 → 1.08 → 1, 0.22 s), its splat lands (I11) and the ready stripe grows (0.15 s). No bar finishes
  mid-video, so the videos don't show it.

**Figma, FinalChallanges `1598:407` (added at your request; nothing else moved):**
- The finished bar's ClaimButton gained a hidden **`Non Selected (state)`** `1623:40`: a `Banner (Non Selected)` copy of
  its banner in #151515 with the dark tabs' drop shadow, and a `Label (Non Selected)` in #9A9A9A.
- **7 new ClaimButtons**, copies of that one, at the same spot on every other bar (x 1662.7, 15.3 px below the bar's top).
  On those, `Non Selected (state)` is shown and `Banner`, `Label` and `Splat Bottom Right` are hidden. Each also carries the
  hidden `Claimed (state)`. The build shows one look at a time.
- **Every bar's reward chips** moved to where you put the finished bar's: gems at x 1479 and coins at x 1550, left of CLAIM.

**Videos:** all six were re-rendered (every bar changed). Kept from before: `videos/v4_no_select_splats/` (click splats on
the left, one CLAIM).

## ★ picks applied (2026-11-03, the user: "Show me what it looks like after the recommended picks set")

All 20 ★ choices in §8 are now the plan, in Figma and in the videos. The first-round videos are kept in
`videos/v1_before_picks/` and the stills in `page/stills_before_picks/`.

**Figma, Challenges `1572:2115` (edited in place; layer ids unchanged). On 11-04 FinalChallanges `1598:407` carried all of these over and became the plan's frame (see above):**
- **D9 / D7:** NEXT REWARD reads **KOI CRATE**, and the ring's `Portrait (Art)` is now the Koi Crate picture (image
  `0b0f2b08…`, on the dark plum well) in place of the reference game's crystal creature.
- **D2 / D5 / D8, every card's copy:**

  | Card (new layer name) | Title | Count | Bar | Chips |
  |---|---|---|---|---|
  | Challenge Complete 3 Daily | COMPLETE 3 DAILY CHALLENGES | 0/3 | your 71 px stub kept | 500 coins |
  | Challenge Complete All 3 Weekly | COMPLETE ALL 3 WEEKLY QUESTS | 1/3 | 192 px (⅓) | 25 gems · 1K coins |
  | Challenge Splat 15 Enemies (Claimable) | SPLAT 15 ENEMIES | 15/15 | full | 10 gems · 250 coins + CLAIM |
  | Challenge Ink 1,000p Of Turf | INK 1,000P OF TURF | 135/1,000 | 78 px | 10 · 250 |
  | Challenge Get 5 Head-Hit Splats | GET 5 HEAD-HIT SPLATS | 4/5 | 460 px | 10 · 250 |
  | Challenge Deal 2,500 Damage | DEAL 2,500 DAMAGE | 63/2,500 | 14 px | 10 · 250 |
  | Challenge Earn 500 Coins From Rounds | EARN 500 COINS FROM ROUNDS | 120/500 | 138 px | 10 · 250 |
  | Challenge Bounce Off A Jump Pad | BOUNCE OFF A JUMP PAD 10 TIMES | 4/10 | 230 px | 10 · 250 |

  The chip groups are now named `Reward Gems` / `Reward Coins`; each kept its right edge, so the chips stay right-aligned.
- **D3 / D17:** `ClaimButton` holds a hidden **`Claimed (state)`** `1594:41`: a #1B1B1B copy of the banner, a check
  vector and "CLAIMED" in #8F8F8F. The build shows it after a claim.
- **D4:** the RESET button (`WeeklyButton` `1572:2682`) holds a hidden **`Sure (state)`** `1594:44` between the label
  and the timer: a red copy of BACK's panel and "SURE?". The timer stays on top.
- **Not edited:** the counters keep 999,999 (the widest value, so the import sizes the text boxes; the game fills in your
  real coins and gems). The orange icon background stays until the D9 swap before release. REWARDS is still yours to
  design (D6); the videos keep the stand-in.

**In the videos (new this round):**
- **D18:** PASS wears the lobby's red count badge ("3" = 1 challenge + 2 tiers to claim) in the tour, console and phone
  videos. It's the same badge the other tabs use, so the lobby frame itself isn't edited.
- **E5:** a third press on a used RESET shakes it (±7 px, 3 swings, 0.25 s) with a red flick (claim video).
- **D16:** pressing a "+" shakes it and shows today's "Soon!" bubble for 1.2 s (claim video).
- Everything else the ★ picks describe was already in the first round (PASS opens Missions, CLAIM, RESET, SPECIAL,
  the REWARDS stand-in, the touch layout, edge pins, the pad focus, ink, textures and splats).

---

## 1. What the reference recording does (measured frame by frame)

Mamba menu, 2936 × 1834 at 60 fps, 11.25 s (the same recording as FinalSettings).

| Moment | What happens | Measured |
|---|---|---|
| Switch to a screen of cards (Settings → Rank, 4.87 s) | The old screen's content goes in 1–2 frames; the background colour switches in the same frame | ≈ 33 ms |
| | The cards fade in one by one (2ND, 3RD, then 1ST), with a small rise | 33–66 ms apart, ≈ 150 ms each |
| | The list rows on the right come in top to bottom | ≈ 33 ms apart, ≈ 130 ms each; all in by ≈ 0.45 s |
| Settings opens (measured for FinalSettings) | Tabs slide in; the panel fades up; the rows drop in; buttons come last | 50 ms apart; 200 ms; 35–50 ms apart; ≈ 0.6 s in all |
| Hover a button | It grows and its glow brightens | ≈ 5 %, ≈ 100 ms |
| Close the menu (5.37 s) | The menu fades out | ≈ 100–150 ms |
| | The lobby panels slide back in from the screen edges | 5.5–5.8 s |

It never uses bounces on whole panels, loops or idle motion. **Pace rule:** every control tween ≤ 300 ms; the whole open
≈ 0.65 s after the SPAWN wipe (the last bar finishes filling at 0.88 s). Ink runs at its own quarter speed (§5a).

## 2. Your earlier picks this plan keeps

- **10-13:** opening a menu plays the SPAWN splat wipe (`UiScreens.OpenWipe`); closing has no wipe.
- **10-15 (Settings):** opening is "a list dropdown": the rows drop in from above.
- **10-15 D11 (Settings):** a RESET acts after a **SURE?** press. RESET here works the same way (D4).
- **10-10 (quests):** the weekly quests, their TAB board in rounds (keyboard only), the reward eruption from the player and
  the "Quest Completed" banner **with no glow** (10-11, your call) all stay as they are.
- **10-12:** Reduce Motion is ignored game-wide; every motion here plays for everyone.
- **11-02 (FinalSettings), all carried over as "the same texturing":**
  - ink splats (`InkFx`) at **Size 0.6**, ink at TimeScale 4 while controls stay fast;
  - only the **two halftones** (the stripes and grunge you removed stay out);
  - the green Map Voting **corner splats** and the **selected-tab splat** on the left of the open tab;
  - **no gooey / animated border** (tried and undone at your request): the panel edge stays still.
- **11-02 (LobbyHUDNewPolished):** the lobby tab bar (Loadout, Inventory, Shop, Gamemodes, Pass), its art and labels; the
  coin / gem bars' "+" show "Soon!" until a store exists.
- **No reversals.** The one change to something live is that the PASS tab opens Missions instead of its "The Pass is on its
  way" coming-soon frame (D1).

## 3. How it will look in Roblox

The look is your Figma frame, drawn the way the importer draws it:
- **Text:** FredokaOne. Roblox's TextSize is **1.155 × the Figma size** (TextSize measures the line, not the letter), which
  draws the same letters as the videos.
- **Shapes:** the rough-edged tabs, tags, CLAIM and BACK are uploaded pictures with 9-slice where they stretch. The cards
  (straight edges with one clipped corner) are a Frame + a small corner picture. The Reward Panel is one picture.
- **Glows:** each green element gets its own glow picture behind it, so the glow can tween (Roblox has no drop shadows).
- **The ring:** two half-ring ImageLabels with a UIGradient each (the usual Roblox progress ring), pink #FF6A88 → #E8264E,
  with its own glow picture.

**Screen tree** (one `MissionsScreen`, built from Challenges with `--board`):

```
MissionsScreen (ScreenGui, Menu layer DisplayOrder 39 = PassScreen's slot, IgnoreGuiInset, ScreenInsets = DeviceSafeInsets)
├ Background            Base Color #FFC85C + Pattern (FinalChallanges), fills the whole screen (also outside the board on 21:9 / 4:3)
├ SplatsBehind          three corner splats (§5d)
└ Board                 1920 × 1080, centred, scaled (§6), AnchorPoint 0.5, 0.5
  ├ Left (pinned left)  RewardPanel (art + PanelTexture), SplatsOnBorder, Rail.SelectedSplat, NextReward,
  │                     Ring (Track, Arc, Portrait), CountPill, ClaimableTag, Daily, Reset, Back
  ├ Centre              SubTabs (Rewards, Challenges, SelectedSplat), List (ScrollingFrame per tab:
  │                     section tags + challenge cards: Card, Stripe, Title, Track/Fill, Count, Chips, Claim)
  ├ Right (pinned right) Coins, Gems (icon, holder, number, +)
  ├ FlyLayer            reward icons in flight, ink droplets
  └ FocusRing           gamepad only
```

**Copy fixes in the videos** (your frame still has the reference game's copy and art):

| In your frame | Becomes | Why |
|---|---|---|
| "5 CHAOS SHARDS" + the crystal creature portrait | KOI CRATE + the Koi Crate picture | The game's own reward; the portrait is the reference game's art (D9) |
| Clear 10 checkpoints · Slide 200 meters · Use the glider · Double jump · Collect 500 shards · Run 1,000 meters | Splat 15 enemies · Ink 1,000p of turf · Get 5 head-hit splats · Deal 2,500 damage · Earn 500 coins from rounds · Bounce off a jump pad 10 times | Real `QuestCatalog` lines at their Easy targets (same bar fractions as your frame) |
| "Complete 5 weekly challenges" 1/5 | "Complete all 3 weekly quests" 1/3 | The live weekly set has 3 quests (D5) |
| 1.5K gems + 1.5K coins on every row | 10 gems + 250 coins (daily); 500 coins / 25 gems + 1K coins (special) | The Easy quest reward is 250 coins today |
| 999,999 / 999,999 | your coins (143,879 in the videos, as on the lobby) / gems 0 | Live counters; gems start at 0 (D8) |

## 4. The screen, element by element

✅ live today · 🆕 small client work · 🔧 needs a new system (from the read-only code map, mirrors of 10-29 to 11-02)

| Element | Game field / system | Default / range | Status |
|---|---|---|---|
| Opening | `UiScreens:Show` + ScreenPolicy `OpenWipe` (Menu layer, Exclusive, FreeCursor, Modal) | wipe Hold 0.35 s | ✅ (🆕 a Missions rule + Keys.UiScreens entry; specs pin the screen count, 25 → 26) |
| PASS tab → Missions | `LobbyController.soonRoute` sends Pass to `PassScreen.Minimal` today | — | 🆕 route Pass here (D1); new **MissionsController** (LobbyController is at 194 / 200 locals) |
| DAILY + timer | No daily set (quests are weekly). `QuestWeek.timeLeftText` already prints "19H 14M" | resets 00:00 UTC | 🔧 QuestDaily (D2) |
| RESET + timer | Closest live thing: the **Quest Reroll** consumable (`RequestUseItem {ItemId, Slot}`) | once a day | 🔧 a daily free redraw (D4) |
| REWARDS / CHALLENGES | — | CHALLENGES opens | 🆕 tabs; REWARDS needs D6 / D7 |
| SPECIAL rows | "Complete all 3 weekly quests" = `Quests.Slots[].Done` count (live data); green bars like the Daily rows (11-04) | 0..3 | 🆕 for that row; 🔧 "Complete 3 daily" counts claims (D5) |
| Daily rows | `QuestCatalog` templates, `QuestPanel.countText` "1,250/5,000" | 6 per day (live: 3 per week) | 🔧 the 6-slot daily draw (D2) |
| Reward chips | Coins: `QuestConfig.Rewards` 250 / 500 / 1000; `ShopModel.formatCount` "1.5K" | — | ✅ coins; 🔧 gems (D8) |
| CLAIM / ✓ CLAIMED + stripe | Today pays on completion (QuestTracker, same write), then the eruption + banner. No claim remote | — | 🔧 deferred payout + `RequestClaimQuest` (D3) |
| NEXT REWARD, ring, 18/19, "2 Rewards Claimable!" | No track. Nearest: `Level` 1–100, `Xp`, `XpToNextLevel` = 800 + 350·L | 19 tiers | 🔧 a season track (D7), or 🆕 Level/XP (D7 alt) |
| Coins counter | `ProfileView.Currency`; HudPolished `SetCurrency` count-up | 0..1e9 | ✅ |
| Gems counter | placeholder, always 0 | — | 🔧 (D8) |
| "+" buttons | HudPolished shake + "Soon!" bubble | — | ✅ reuse (D16) |
| BACK / B / Backspace | Lobby `InputRouting` Back (Pass already allowed) → `LobbyController:Back()` | — | ✅ |
| LB / RB, Q / E | InputRouting TabPrev / TabNext (Shop, Loadouts, Inventory today) | — | 🆕 add Missions |
| PASS badge | Shop has a badge, Pass none | — | 🆕 claimable count (D18) |
| Data | Profile schema v12; `Quests = {Week, Slots{…, Progress, Reward, DoneAt, Paid}}` | — | 🔧 v13 for daily slots, track, gems |

## 5. Motion: every tween

Pace: every control ≤ 300 ms; rows 35 ms apart; the open is done by 0.65 s after the wipe. Times are from the start of
the moment; "+0.10" is a delay.

| # | Moment | What moves | TweenInfo |
|---|---|---|---|
| **M1** | **Open** (at the wipe's `OnReveal` + 0.05 s) | Reward Panel slides in from the left | X −70 → 0, 0.22 Cubic Out; fade 0.16 Quad Out |
| | | NEXT REWARD | +0.06: Y −10 → 0, 0.15 Cubic Out + fade |
| | | Ring | +0.10: UIScale 0.86 → 1, 0.22 Back Out + fade 0.18; +0.14: the arc sweeps 0 → 18/19, 0.45 Cubic Out |
| | | 18/19 pill, Claimable tag | +0.22 / +0.27: UIScale 0.8 → 1, 0.18 / 0.20 Back Out |
| | | DAILY, RESET, BACK | +0.16 / +0.21 / +0.30: X −46 → 0, 0.15 Cubic Out + fade |
| | | REWARDS, CHALLENGES | +0.08 / +0.13: Y −18 → 0, 0.16 Cubic Out + fade |
| | | Coins, gems | +0.10 / +0.15: Y −18 → 0, 0.16 Cubic Out + fade |
| | | Section tags + cards (10) | +0.18 + 0.035·i: Y −14 → 0, 0.15 Cubic Out + fade |
| | | Each bar + count | +0.08 after its card: 0 → value, 0.30 Cubic Out; the count counts with it |
| | | CLAIM, green stripe | +0.16: pops up, UIScale 0 → 1, 0.28 Back Out (11-04; was 0.6 → 1, 0.22); +0.12: stripe ScaleY 0 → 1, 0.15. Only finished bars have one up |
| | | CLAIM's splat (11-04) | none on open: it shows only when CLAIM is clicked (the last 11-04 change; it landed at +0.20 before) |
| **M2** | **REWARDS ⇄ CHALLENGES** | old list | gone at once (fade 0.08 Linear), as the reference does |
| | | tabs | green / dark art cross-fade 0.12 Quad Out; the new tab pops (UIScale 1 → 1.08 → 1, 0.16) |
| | | new list | +0.06 + 0.035·i: Y −14 → 0, 0.15 Cubic Out; bars refill 0.30 at +0.14 |
| | | selected-tab splat | jumps to the new tab at +0.04 and lands (§5a I2) |
| **M3** | **Press** (every button) | the button | UIScale 1 → 0.94, 0.06 Quad In; back 0.14 Back Out; its splat lands at its left end in the button's colour, holds 0.35, dries 0.20 Quad In (11-04, D24 / D26) |
| **M4** | **Hover / pad select** | buttons | UIScale +5 %, glow transparency 0.61 → 0.21, 0.10 Quad Out; no ink: splats come only with clicks, except CLAIM, which wears its selected splat (D27) (11-04; the selection splat of earlier that day is `SelectSplat = "Hover"`). A hidden CLAIM (mission not done) can't be hovered or focused |
| | | cards | background #282828 → #343434, 0.10 Quad Out (cards don't grow) |
| **M5** | **RESET** (★ D4) | 1st press | art → red, label → **SURE?** (0.12 Quad Out), pop 0.18; a 2 s window |
| | | 2nd press | each unfinished card flips: ScaleY 1 → 0 (0.09 Quad In), new line, 0 → 1 (0.16 Back Out), 35 ms apart; RESET dims to 55 % (0.2 s) until the daily reset |
| | | RESET when used | **E5 deny**: ±7 px shake, 3 swings, 0.25 s, plus its own dark splat (#262626) |
| **M6** | **Claim** | CLAIM | M3 squash + its drawn splat lands again (10 drops, I5); +0.08: → **✓ CLAIMED** (0.14 Quad Out); stripe ScaleY 1 → 0, 0.16 Cubic In; its splat takes CLAIMED's dark and dries (×0.85 + fade, 0.30 Quad In, from +0.30) |
| | | rewards (E6) | each chip sends 5 icons, 40 ms apart (+60 ms per chip), on a curve to its counter, 0.52 InOut Cubic, ×1.35 mid-flight |
| | | counters (E7) | each icon adds a fifth (0.16 Quad Out); icon ×1.18, number ×1.08 bump, 0.16 |
| | | the track | +0.75: ring sweeps to the next tier, 0.30 Cubic Out (+ I6); +1.0: pill and tag change and pop (0.24 / 0.26) (+ I9) |
| | | SPECIAL | +1.15: "Complete 3 daily challenges" 0/3 → 1/3, 0.30 Cubic Out |
| | | a REWARDS tier | the same CLAIM + fly; the claimable count goes down by one |
| **M7** | **Timer roll** (once a minute) | DAILY / RESET time | old text Y → −height + fade, new from +height, 0.18 Cubic Out |
| **M8** | **Scroll** (touch, long lists) | the list | momentum ease, 0.45–0.70 Cubic Out; soft edges (E8) |
| **M9** | **Close** (BACK, B, Backspace) | cards | fold up bottom-first: fade + Y −10, 0.09 Quad In, 20 ms apart |
| | | everything | then fade + UIScale 1 → 0.985, 0.20 Cubic In; the background 0.22; the ink dries with it (≈ 0.44 s in all) |
| **M10** | **Touch** | — | no hover; the press (M3) starts on touch-down |
| **M11** | **A mission is done** (11-04) | its bar, chips, CLAIM | +0: bar fills, 0.30 Cubic Out; +0.30: chips slide left to make room, 0.22 Cubic Out; +0.36: ready stripe ScaleY 0 → 1, 0.15; +0.38: **CLAIM pops up** (Visible, UIScale 0 → 1, 0.28 Back Out, fade-in 0.12 Quad Out), without its splat (that waits for a click). Until then the CLAIM is hidden |

**Roblox shape:** one `MissionsMotion` module that holds this table as data, copying FinalSettings' `SettingsMotion`
(`T.<Moment>.<Part> = Spec{Time, Style, Dir, Delay, Stagger, From, To, Peak}` plus `tween` / `at` / `bump`). Cards fade
with the same `fadeTree` helper (each descendant's transparency, no CanvasGroups, so text stays crisp).

```lua
-- MissionsMotion.T.Open.Cards = { Time = 0.15, Style = "Cubic", Dir = "Out", Delay = 0.18, Stagger = 0.035, From = -14 }
local function tween(obj, spec, goal, delay)
	local info = TweenInfo.new(spec.Time, Enum.EasingStyle[spec.Style], Enum.EasingDirection[spec.Dir], 0, false, delay or 0)
	local tw = TweenService:Create(obj, info, goal); tw:Play(); return tw
end
```

### 5a. Ink splat effects (as FinalSettings: `InkFx`, Size 0.6, ink at TimeScale 4)

The game's `Client.UI.InkSplat` language through `Menus.Model.SettingsInk` (Press / Land / Spray / Flick / Dot / Close).
Green #49F365; red #FF3D5E for BACK and SURE?; the ring's own pink for the ring; gold / blue for coins / gems.

| # | When | The splat | Kit |
|---|---|---|---|
| I1 | Open | Two splats land behind the Reward Panel 0.05 s apart (darker green, then green) and peek out of its slanted edge; at +0.12 the selected-tab splats land on DAILY and CHALLENGES with 6 droplets each and stay | `OpenFlash` (Panel) + Land (Stamp) |
| I2 | REWARDS ⇄ CHALLENGES | The sub-tab splat jumps to the new tab 0.04 s after the switch and lands (×1.6 → 0.96 → 1, up to 6° settling straight) with 6 droplets | Land (Stamp) |
| I3 | Any press | **The button's splat lands at its left end, in the button's colour** (11-04 latest): 1.43 × its height, 6 droplets in the same colour; it holds 0.35 s and dries 0.20. The "+" squares wear theirs centred. Earlier: an ink burst in green / red at the same spot (`ClickBurst`) | Land (Stamp) / Dry |
| I4 | Hover, pad select | **No ink, except CLAIM** (11-04): CLAIM's selected splat lands behind its left end (3 drops), stays while it's selected and dries when let go (D27). Earlier that day the button's selection splat landed here and pad-focused cards flicked 2 drops (`SelectSplat = "Hover"`) | — |
| I5 | CLAIM | The splat you drew on CLAIM lands again with 10 green droplets, then takes CLAIMED's dark as it dries (D22). Earlier: a burst and a dot at the same spot | Land (Stamp) / Dry |
| I6 | The ring moves | A pink splat lands behind the ring, 6 droplets | Land (Splat) |
| I7 | Coins / gems land | A dot behind the counter icon, gold or blue, 3 droplets | `Dot` |
| I8 | RESET flip | A dot on each new challenge line, 3 droplets | `Dot` |
| I9 | Claimable tag changes | It lands like a stamp, 6 droplets | Land (Stamp) |
| I10 | Close | The ink fades and dries with the screen | `Close` / Dry |
| I11 | CLAIM is clicked (11-04, FinalChallanges) | **The splat on the CLAIM button shows only when CLAIM is clicked** (the last 11-04 change): it lands (×1.6 → 0.96 → 1) with 10 drops, then takes CLAIMED's dark and dries (D22). Before, it landed with the button on open and in M11 | Land (Stamp) / Dry |

Droplets follow the kit's budget: 10 on High, 6 on Medium, none on Low.

### 5b. Effects

| # | Effect | Where | Roblox |
|---|---|---|---|
| E1 | **SPAWN splat wipe** (kept, 10-13) | opening from the lobby | `UiScreens.OpenWipe`; M1 starts at `OnReveal` |
| E2 | **Green glow** | open tabs, CLAIM, tags, BACK (red) | a glow picture behind each; ImageTransparency tweens on hover / press |
| E3 | **Pop and squash** | tabs, pill, tag, CLAIM, every press | UIScale tweens (sine bump) |
| E4 | **Bars fill + counts** | every card | Fill Size.X tween; the count follows the value each frame |
| E5 | **Deny** | RESET when already used | ±7 px shake + RESET's own dark splat at its left end (11-04 latest; a red flick before; the dark CLAIM's grey shake went earlier that day) |
| E6 | **Rewards fly** | CLAIM → counters | pooled ImageLabels on a quadratic curve (FlyLayer) |
| E7 | **Counter count-up + bump** | coins, gems | today's HudPolished count-up style |
| E8 | **Soft list edges** | phone / tablet (the list scrolls) | UIGradient transparency on the ScrollingFrame + a thin scroll bar |
| E9 | **Focus ring** | gamepad | white 4 px ring + green glow, glides 0.12 s; a focused CLAIM also wears its selected splat (D27) |
| E10 | **UI sounds** (D19) | hover, click, claim coins, reset flip, deny | UI bus, short cues |

Left out on purpose: idle loops (no breathing CLAIM, no moving background), bounces on whole panels, drips, and any border
animation (your 11-02 "undo" on Settings).

### 5c. Textures on the frame (added 2026-11-03, the user: "use the same texturing that you did for settings")

Exactly FinalSettings' final set: two halftones from ui-resources.com, white on clear, at low strength, under the text
(credits as in `reference/final_settings/textures/SOURCES.md`: amz and Akie; the site states no licence).

| Texture | Where | Strength | Figma |
|---|---|---|---|
| ~~Fine halftone (Akie)~~ | ~~Top-right corner of the Reward Panel, 10 %~~ | — | **removed by you in FinalChallanges (11-04)**; don't add it back unless you ask |
| Bold halftone (amz) | Right end of the open DAILY tab, 143 × 144 | 25 % | `Tab Texture` `1598:538` in DailyButton (FinalChallanges) |
| Bold halftone (amz) | Right end of the open CHALLENGES tab, 143 × 144 | 25 % | `Tab Texture` `1598:567` in ChallengesButton (FinalChallenges) |

No stripes, no grunge (you removed both from Settings). In Roblox the halftones are baked into the panel and tab pictures,
as on Settings (`MissionsMotion.Textures = false` gives the untextured pictures). When the open tab changes, the textured
art cross-fades with it.

### 5d. Corner splats and selected-tab splats (added 2026-11-03, as FinalSettings §5d)

The white voter splat from Map Voting (`c0c1118a…`), tinted the settings green #49F365, each a group of a `Splat Shape`
alpha mask over an `Ink` rect (recolour = change the Ink fill).

| Splat | Centre (board px) | Size | Turn | Layer (Figma) |
|---|---|---|---|---|
FinalChallanges' splats (11-04, as you placed them; ids are FinalChallanges'):

| Splat | Centre (board px) | Size | Turn | Layer (Figma) |
|---|---|---|---|---|
| Top left | 674.7, 252.7 | 190 | −18° | `Splats Behind` `1598:498`: behind the SPECIAL tag and the first card's left end |
| Top right | 1650, 246 | 130 | 75° | `Splats Behind`: behind the first SPECIAL card's top edge |
| Bottom right | 1806.5, 981 | 159 × 150 | 28.6° | `Splats Behind`: behind the last card's right end |
| Bottom left | 675.5, 983.5 | 120 | −40° | `Splats On Border` `1598:511` (in Reward Panel, under the list): behind the last card's left end |
| Selected tab: DAILY | 34, 781 | 147 | 9° | `Splats Rail` `1598:515` (`Board Clip` 440 × 1080 mask): behind DAILY's left end |
| Selected sub tab: CHALLENGES | 1252, 129 | 120 | 9° | `Splats Sub Tabs` `1598:561`: behind both sub tabs, at the open tab's left end |
| CLAIM (new) | 2.8, 28.1 into the 128 × 46 button (1665.5, 546 on the board) | 59.9 × 57.1 | 29.2° | `Splat Bottom Right` `1598:734`, the top layer of ClaimButton: over the button's left end |

All stay inside the 1920 × 1080 board. The group itself is 1922 × 1106 now, because it has no Screen Mask and the Reward
Panel's art spills past the board (D21). The sub-tab splat moves to REWARDS when you switch and lands there (I2). The DAILY
one stays, since DAILY is always the open list. The CLAIM splat belongs to its button (I11, D22). The two non-square splats
use the image as Figma's FILL does (cover).

In Roblox: one ImageLabel per splat, reusing MapVotingScreen's image with ImageColor3 (the CLAIM one is a child of the
button, so the button's UIScale carries it). `MissionsMotion.CornerSplats = false` removes them.

## 6. Scaling: PC, console, tablet and phone

The board is your frame at 1920 × 1080, AnchorPoint 0.5 / 0.5, scale = min(W / 1920, H / 1080). The background art fills
the whole screen. The Reward Panel's picture always reaches the screen's left, top and bottom edges.

| Device | Layout | What changes |
|---|---|---|
| **PC 16:9** | the board at 100 % | nothing: your frame exactly (`page/stills/figma_vs_preview.jpg`) |
| **Ultrawide 21:9** (★ D11) | edge pins | the left column (panel, ring, DAILY / RESET, BACK) sticks to the left edge, coins / gems to the top right, the list and sub tabs stay centred |
| **Console / TV** | ×0.92 for the title-safe area | glyphs: LB / RB on the sub tabs, X on RESET, B on BACK; the focus ring; DAILY / RESET float in from the edge as in your frame (11-04) |
| **Tablet** (touch, ≥ 500 pt tall) | touch layout, 1067 × 800 canvas | panel 430 px, ring 168 px, rows 92 px, sub tabs ×0.9, text 17–34 px; DAILY / RESET inset 18 px like your frame; the chips leave room for the CLAIM splat |
| **Phone** (touch, < 500 pt tall; 844 × 390 pt) (★ D10) | touch layout, 1097 × 507 canvas shown ×1.75 | panel 330 px; rows 82 px ≈ 63 pt; CLAIM 118 × 56 ≈ 43 pt; titles 19 px ≈ 14.6 pt; timers 18 px; the list scrolls with soft edges; Roblox's own top bar keeps the top-left 56 px |

The plain scaled board on a phone would leave the card titles at about 6.5 pt, so phones and tablets get the touch layout.

**Gamepad graph** (★ D12):
- On open the ring sits on the **first CLAIM**; with nothing to claim, on the first daily card.
- ▲ ▼ move through the cards (section tags are skipped); A on a claimable card claims; other cards are read-only.
- ◀ from the list goes to the left column (DAILY → RESET → BACK); ▶ comes back to the card it left.
- **LB / RB** switch REWARDS / CHALLENGES; the ring jumps to the first thing on the new tab.
- **X** = RESET (twice: SURE? first); **B** = BACK from anywhere; Y does nothing here.
- Reuse FinalSettings' console pattern (pad CAS priority 3101, Modal SelectionGroup, `LobbyController.Defaults`).

**Keyboard:** Q / E switch the sub tabs (like the other lobby screens), Backspace closes, the mouse does the rest. No new
key (D20).

**Touch:** no hover; a press starts on touch-down (M10); the "+" tiles and the 36 pt claimable tag get invisible 44 pt
touch areas; the list scrolls with momentum (M8).

## 7. Building it (when you say go)

1. **Import** FinalChallanges `1598:407` with `figma-roblox-ui-import --board` into `StarterGui.UI.Drafts`, taking the
   board from its `Base Color` rect (D21: the group is 1922 × 1106 without a Screen Mask), then the runtime template
   `UI.MissionsScreen` (DisplayOrder 39). Base Color + Pattern become the Background (a Frame + the pattern picture, so
   the colour stays recolourable).
2. **Route** the PASS tab here (D1): flip `soonRoute` for Pass; `PassScreen.Minimal` stays as the rollback.
3. **`MissionsController`** (its own module; LobbyController is at 194 / 200 locals) + **`MissionsMotion`** (§5 as data,
   `InkFx` / `Textures` / `CornerSplats` switches) + the binder for cards, tabs, ring and counters.
4. **🆕 client work:** sub tabs, the weekly-quests SPECIAL row, the PASS badge, InputRouting (Back, TabPrev / TabNext), the
   gamepad graph, the touch layout, the Soon! "+" bubbles, hidden CLAIMs + `PopClaim` (M11) with the chips' two spots.
5. **🔧 systems** (each behind its decision): QuestDaily (6 daily slots, 00:00 UTC, schema v13) · the claim step
   (`RequestClaimQuest`, RequestSchemas, RemoteFuzz, Contracts count) · the daily free RESET · the 19-tier track · gems.
   They can ship one by one: the screen first on today's data (D2–D8 alternatives), the systems after.
6. **Go live** with `roblox-ui-go-live` (dispatcher, rollback, swap, specs, playtest, CHANGES.md).
7. **Checks:** the importer's 11 sizes; Studio's device emulator (phone, tablet) and a gamepad; your own Player (Reduce
   Motion on must change nothing); specs for MissionsMotion numbers, the claim remote and the screen count.

## 8. Decisions (★ = chosen: all applied 2026-11-03; the videos show them)

| # | Question | ★ Recommendation | Other options |
|---|---|---|---|
| **D1** | Where Missions opens | **The lobby's PASS tab** (it only shows "The Pass is on its way" today, and Missions is your pass: REWARDS + CHALLENGES) | a "Daily Rewards" button in the top bar · a 6th lobby tab · a J key |
| **D2** | What the daily challenges are | **6 a day** from the live QuestCatalog at Easy targets, reset 00:00 UTC (🔧) | show the live 3 weekly quests here instead (DAILY → WEEKLY, client only) |
| **D3** | CLAIM | **Rewards wait for CLAIM** (🔧 claim remote). A challenge finished mid-match still shows your Quest Completed banner ("claim it in Missions") and the PASS badge | pay at once as today; finished rows just show ✓ CLAIMED |
| **D4** | What RESET does (your label) | **Redraws your unfinished daily challenges once a day**, after SURE? (your Settings D11 pattern); its timer is the daily reset; dimmed when used | spend a Quest Reroll item per challenge (live item) · a plain "resets in" plate · a WEEKLY tab (the reference had one) |
| **D5** | SPECIAL rows | **"Complete 3 daily challenges"** (counts claims, as your 0/3 beside a 10/10 shows) + **"Complete all 3 weekly quests"** (the live weekly set) | hide SPECIAL until later |
| **D6** | REWARDS tab | **Design it in Figma before the build**; until then the stand-in in the videos (tiers in the card style) | build the stand-in as is · hide REWARDS |
| **D7** | NEXT REWARD, ring, 18/19, claimable | **A 19-tier season track** fed by claimed challenges (🔧) | client-only Level / XP: ring = XP in the level, pill = level, next reward = the 150-coin level-up, no claimable tag |
| **D8** | Gems | **Keep gems as designed**: Missions is where gems come from (🔧 profile field) | coins only, with the live consumables as chips |
| **D9** | Reference copy and art | **The game's own**: real quest lines, KOI CRATE + its picture. FinalChallanges already swapped the video picture for your recolourable Base Color + Pattern; that pattern's shapes were rebuilt from the same reference video, so give it the game's own shapes before release | keep the placeholders for now |
| **D10** | Phones and tablets | **The touch layout** (§6) | the plain scaled board (≈ 6.5 pt text on a phone) |
| **D11** | Wide screens | **Edge pins** (left column left, coins right, list centred) | the whole board centred, with the panel art stretched |
| **D12** | Gamepad focus on open | **The first CLAIM**, else the first daily card | the CHALLENGES tab |
| **D13** | Ink splats | **On, as Settings**: `InkFx` true, Size 0.6, TimeScale 4 | Size 1 / 0.4 · off |
| **D14** | Textures | **On**: the two tab halftones (FinalChallanges dropped the panel's one on 11-04) | stronger (×1.5) · off |
| **D15** | Splats' colour | **The settings green** #49F365, four corners + both selected-tab splats | a darker orange · the player's ink · corners only · off |
| **D16** | "+" buttons | **Today's "Soon!" bubble** until a coin / gem store exists | open the Shop tab |
| **D17** | Claimed cards | **Stay in place, dimmed, ✓ CLAIMED** | sink to the bottom · disappear |
| **D18** | PASS badge | **A red count** of claimable challenges + tiers, like Shop's (shown in the videos; the build turns on the badge the other tabs already use) | none |
| **D19** | Sounds | **UI bus cues** (hover, click, coins landing, flip, deny) from your SFX plan once they exist | silent for now |
| **D20** | Keyboard | **No new key**: PASS tab, Q / E for the sub tabs, Backspace closes | J opens Missions |
| **D21** | The board for the import (11-04) | **Take it from `Base Color`** (1920 × 1080 at the board's corner), so your frame stays exactly as it is | put a 1920 × 1080 Screen Mask back as the first layer (the earlier frames had one) |
| **D22** | The CLAIM splat (new in FinalChallanges) | **Your call (11-04, last): only when CLAIM is clicked**; it lands, then takes CLAIMED's dark and dries (I11, `ClaimSplat = "OnClick"`). Hidden at rest in Figma too. Every CLAIM carries it, REWARDS tiers too | on the button at rest, landing with it (`"Rest"`, the ★ until 11-04) · stays green after claiming |
| **D23** | Where a click's splat appears | **Your call (11-04): at the left end of the bar you clicked** (`ClickSplatSide = "Left"`); the "+" squares stay centred | the middle (as before) · the "+" squares on their left too |
| **D24** | When a button's splat shows (11-04) | **Your call (latest): only when it's clicked** (`SelectSplat = "Click"`). Hover and pad focus just grow it and light its glow. ★ It holds 0.35 s, then dries | while selected (mouse over / pad focus), as earlier on 11-04 (`"Hover"`) · stays on after the click until another button is clicked |
| **D25** | CLAIM on every bar (11-04) | **Your call: every bar has a CLAIM, hidden until its mission is done; then it pops up** (M11, `ClaimReveal = "PopUp"`). This replaces the dark non-selected CLAIM tried earlier on 11-04 | a dark CLAIM on unfinished bars (`"Dark"`, earlier on 11-04) · a CLAIM that fades in without the pop |
| **D26** | The splat's colour (11-04) | **Your call: the button's own colour**, read from its Figma art (green CLAIM / DAILY / open tab, red BACK, dark RESET). ★ It takes the colour the button shows once clicked (RESET's first press is red, like SURE?), and the ink burst is folded in (`ClickBurst = false`) | the fixed green / red of earlier · keep the ink burst too |
| **D27** | CLAIM when selected (11-04) | **Your call: CLAIM buttons get a splat while selected** (mouse over / pad focus): the green selection splat behind their left end (`ClaimSelectSplat`). ★ The splat you drew on CLAIM still waits for the click | click-only like the other buttons · use the drawn splat for the selected state too |

## 9. Files

| Path | What |
|---|---|
| `source/motion_reference.mov`, `source/frames/` | the Mamba recording (copied from final_settings) and the Rank card sheet |
| `preview/missions.js` | the engine: `MS.build` (BOARD + `touchGeom`), cards, ring, motions M1–M11 (`ui.complete` = M11; `BOARD.chipPos` / `chipPosReady`), `makeFx` (ink), `tex()`, `MS.wipe`, `MS.device`; switches `MS.INK.on`, `MS.TEX.on`, `MS.SPLATS.on`, `MS.SELECT.mode` ("click" / "hover"), `MS.CLICK.burst`, `MS.CLAIMSPLAT.rest`, `MS.CLAIMSELECT.on`; button colours `MS.BC` |
| `preview/demos.js` | tour, claim, console, phone, scaling + `rest_*`, `hover_all`, `click_all`, `reset_dark` still demos |
| `preview/art/` | Figma exports: `bg_final.png` (FinalChallanges' Base Color + Pattern; `bg_base.png` was the old video picture), `figma_final_board.png` (your frame on the board, for the comparison), tabs, tags, CLAIM, BACK, pill, icons; `portrait_koi.png` / `reward_koi_crate.png`, `ink/`, `tex/`, `lobby/` |
| `kit/`, `tools/` | the preview kit + Swift tools; `tools/render_videos.sh` re-renders every video |
| `videos/` | the six videos + posters (FinalChallanges, click splats on the left, selection splats, CLAIMs that pop up when a mission is done, splats only on click in the button's colour); `v9_gold_special/` = gold Special bars; `v8_claim_click_only/` = CLAIM without its selected splat; `v7_claim_splat_drawn/` = CLAIM's splat at rest; `v6_hover_splats/` = the hover selection splats; `v5_dark_claims/` = the dark non-selected CLAIMs; `v4_no_select_splats/` = before the selection splats and the extra CLAIMs; `v3_centred_clicks/` = FinalChallanges with centred click splats; `v2_picks_old_frame/` = the picks on Challenges; `v1_before_picks/` = the first round |
| `page/index.html`, `page/stills/` | the plan page (`page/stills_before_picks/` = the first round's stills; `stills_v5_dark_claims/` = the dark CLAIM round; `stills_v6_hover_splats/` = the hover splat round; `stills_v7_claim_splat_drawn/` = CLAIM's splat at rest; `stills_v8_claim_click_only/` = before CLAIM's selected splat; `stills_v9_gold_special/` = gold Special bars) |
| **Ports** | 9347 (videos) / 9348 (stills, page checks) |
