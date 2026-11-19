# FinalGameplayHUD build: roster piece (top 10) — CHANGES (2026-10-21)

Piece "roster" of the FinalGameplayHUD build (`../CONTRACT.md`), session final-roster. Plan: `../../PLAN.md` §5 R1-R9 with
D6, D7, D29 and the §2b size. Motion ported from `../../preview/src/final.js` (ranking, relayout, slotX, makeCard,
renderRoster, sprayCard, the trophy) and checked against `../../videos/final_top.mp4` / `final_intro.mp4` frame sheets.

## What changed in WIP (studio f25a5253-…, place 116196356143708)

Two NEW scripts and one NEW template subtree; nothing existing was edited (so there are no `before/` copies).

| Script | Bytes | Checksum `(h*31+byte) % 2^32` | Local copy |
|---|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew.Final.Roster` (ModuleScript) | 64130 | 3298905133 | `after/Roster.lua` (= `code/Roster.lua`) |
| `ServerStorage.Tests.Hud.FinalRoster.spec` (ModuleScript) | 40275 | 2534882736 | `after/FinalRoster.spec.lua` |
| `ServerStorage.Tests.Hud.FinalHud.spec` (the specs piece's; 3 hunks on 2026-10-23 at the lead's request) | 29625 | 58613765 | `after_1023/FinalHud.spec.lua` (before: `before_1023/`, 29384 / 2230669158) |

Earlier pushes the same day (superseded): Roster 51431 / 1861498066, 53813 / 1998554523, 56075 / 1614898012 (the first
bake; its YouMark was a ▼ glyph), 57882 / 247269507 (before the fade fix), 61334 / 2158149385 (the fade fix, 10-21) and
63273 / 3434285080 (10-23 without the halo); spec 24787 / 3088992024, 24814 / 2850332053,
27118 / 924655537, 31806 / 2925711901, 31949 / 3250916144, 32501 / 514214551, 35618 / 1636551977 and 39991 / 901312095. The fade fix went in with multi_edit (8
hunks on Roster; 1 on the spec, renamed FinalRosterSpecEdit for the edit because the tool can't address a dotted name,
then back), simulated locally first and checked by checksum.

**Template:** `StarterGui.UI.Drafts.GameplayHUDScreen_Final.Screen.Top10`, baked with `Roster.bake(screen)` (the lead's
request; first bake ~18:10, re-baked ~22:40 for the triangle ▼ after checking nothing had been edited): 39 authored parts
(Archivable, no `HudNewRuntime`, every anchor 0.5), ZIndex 4 (over the lead's Points splats at 3), centre (960, 205),
1200 × 190, `UIAspectRatioConstraint` 6.316, a `Note` attribute. Children:
- `CardTemplate` (hidden, posed as a 2nd of 10): `Splat` (InkTint = true, CardSplat_tint) and `Gloss` (CardSplat_gloss), both
  at 138/136 of the card box; `Well` (dark gradient circle, 2.1 px edge) > `Avatar` + `Hit`; `Ring`; `Cross` ("X");
  `Kills` and `Rank` as Frame { Shadow, Text } with sample text "17" / "2nd";
- `Trophy` (ImageLabel, R36) on the 1st card's spot;
- `YouMark` over the 10th card: the drawn 18 × 12 triangle, a Frame (22 × 16) { `Edge` (dark, 0.5 px larger, 1.5 px lower,
  80 %), `Fill` (gold) }, each a box of two halves (`Left`, `Right`) cut by hard `UIGradient` steps at ±45°.

## Change 2026-10-23: no black circle, no ▼ (the user, relayed by the lead with a live capture of the row)

> "On the 1-10 players remove the black circle, have it just show the player icon. Remove the arrow right above the
> player that represents you the player (Give a different animation"

- **No dark well:** the `Well` (its gradient fill and dark edge) is gone. Each card shows the player's round headshot
  (`Avatar`, UICorner 0.5) straight on the splat at the well's old spot (a third of the card), with the hit flash (`Hit`)
  on it. No edge on the icon: a ring would bring the circle back.
  - **A player with no headshot** (a bot without AvatarUserId / UserId) gets `Glyph`: the live cards' placeholder person
    icon (Trythis import R5, `rbxassetid://127006283025520`), its figure 0.3 of the card wide on the icon spot, tinted
    30 % toward their ink.
  - Splatted cards keep the grey and the cross (now over the icon); the person icon greys with them.
- **No ▼:** `YouMark` is gone (a template that still has one gets it hidden). Your card is marked by the lead's proposal:
  - your card **breathes** ×1.00 ↔ ×1.05 over 1.6 s (`Roster.Breathe`, `Roster.BreathePeriod`);
  - **`YouGlow`**, a soft gold #FFDE36 glow 1.08 × the card's width (`Roster.GlowSize`), sits **under every card**
    (ZIndex 1 in Top10; the cards take 3-12), so it never covers one. It is a faint disc, a 3 px ring and a blurred halo
    (a `UIShadow` "Halo", blur 14 / spread 8 px at 1080p through the Scaler's BaseBlur / BaseSpread, the HUD's glow look).
    It pulses in step with the breathe: the ring's and the halo's alpha 0.25 ↔ 0.6, the disc's a quarter of that
    (`Roster.GlowAlpha`, `Roster.GlowDisc`). A first try with only a disc and a ring looked flat and muddy over the
    sky (`captures/1023_peak.jpg`); the halo reads as a glow (`captures/1023_final_pulse.png`: the top and the bottom of
    the pulse).
  - It follows your card through slides, hops, rank flips, pops and dry-aways, and greys with it when you're splatted.
  - Phones: the same.
  - Reduced motion (`ctx.Reduced`, else `UiFx.IsReducedMotion`, which the game ignores unless `HonorReducedMotion`): no
    breathe, the glow steady at its brightest.
  - Your yellow rank label is kept.
- **Template:** `UI.GameplayHUDScreen.Screen.Top10` re-baked with `Roster.bake` (29 authored parts, no runtime tags, anchors
  0.5, the same rect and ZIndex, the Note kept): CardTemplate { Splat, Gloss, Avatar > Hit, Glyph, Ring, Cross, Kills,
  Rank }, Trophy, YouGlow { UICorner, UIStroke, Halo }. Checked unchanged since the previous bake before each re-bake.
- **Checks:** Hud/FinalRoster **20 passed, 0 failed**; Hud/FinalHud **7 passed, 0 failed** (after the re-bake). Studio
  captures of a copy of the live Top10: `captures/1023_final_peak.jpg`, `captures/1023_final_low.jpg`.
- **Verified live** (the lead's playtest, same checksums 64130 / 40275 / 29625): no Well parts, no visible YouMark, YouGlow
  under your (yellow-ranked) card, the icons straight on the splats, a splatted card grey with its cross
  (`../lead/captures/check_top10_icons_glow_zoom.png`). Still unseen: a phone.
- **Specs:**
  - Hud/FinalRoster: no Well / YouMark anywhere; two new cases (the icon + its stand-in + the hit flash on it; your
    breathe + glow in step, with reduced motion).
  - Hud/FinalHud (the specs piece's, edited at the lead's request): `Top10.YouGlow` instead of `Top10.YouMark`,
    `CARD_PARTS` without Well and with Glyph, and its GONE list now asserts `Top10.YouMark` and `Top10.CardTemplate.Well`
    are absent.

## Fix 2026-10-21 (evening): cards invisible in live rounds (the lead's playtest + the user's screenshot)

- **Symptom:** in real rounds the 10 `Card_<id>` frames were Visible with UIScale 1 and a normal size, but every part read
  transparency 1 (Splat, Gloss, Avatar, Kills); the Trophy and the YouMark showed.
- **Cause** (UiScreens.Transitions, read from its source): a show / hide fade `capture()`s every part of the screen whose
  transparency is below 1 (the hidden `CardTemplate` too), drives them toward invisible and back while it runs (`render()`), and
  writes the recorded values back when it ends (`settle()`). The row clones its first cards on the HUD's first Step, which
  falls inside the first fade-in, so each clone copied the template's faded transparencies (≈ 1). The card's fader then took
  those as the card's authored values (and cached its alpha), so the cards stayed invisible. Trophy / YouMark aren't clones:
  the fade restored them.
- **Fix** (Roster.lua):
  - a card's authored transparencies come from a snapshot of the `CardTemplate` taken when the row binds (at rest), matched by
    path below the card, never from the fresh clone (`authoredOf`, `fader(card, authored)`); if the row were ever bound
    mid-fade, the snapshot waits for the first Step with no fade running and the cards' fades are rebuilt from it;
  - `fadeTo` keeps no cached alpha: every frame it compares each part's live value with what it should be and writes only
    what differs, so a fade's write-back is healed on the next frame;
  - while the screen's own transition runs (`UiScreens.Transitions.IsRunning(gui)`), the cards leave their transparencies to
    it, so they fade in / out with the rest of the HUD, and heal right after;
  - the other transparency writes were already per frame against live values (Hit compares the live value; Cross and Ring
    are written every frame while they show).
- **Spec:** two new cases: a fade's write-back of 1 over every card part is redrawn on the next Step; cards cloned while the
  template is mid-fade get the template's look at rest.
- **Verified live** (the lead's playtest, ~19:58): in a real TDM round after the HUD's fade-in all 10 `Card_<id>` frames draw
  (Splat.ImageTransparency 0, Kills text 0): ranks, kill counts, the trophy on 1st, the greyed cards with their cross and the ▼
  over yours (`../lead/captures/playtest2_top10_fixed.jpg`).

## Interface (what the lead's `Final` calls; it already does, via its child context)

- `Roster.new(ctx) -> Roster?`, ctx `{ Root (the Screen), Store, Goo?, Lib { Ui?, KillBarModel }, Motion? }`. `Motion` (HudMotion)
  gives the entrance its clock (key `"Timer"`, the row starts 0.35 s after the cue); without it the row runs its entrance
  from its first fill. Returns nil without a Root, a Store or `Lib.KillBarModel`.
- `:Step(frame, info, entry)`: frame `{ Dt, Now, Device }` (`Device == "Touch"` = phone rules), info `{ MapOpen? }`.
- `:OnEvent(name, payload, now)`: `CombatantEliminated` → the killer's card punches and sprays at once, the victim's card
  greys at once. The record's `Kills` / `Alive` do the same when no event comes; the two are de-duplicated both ways
  (1.5 s window), so a splat sprays once whichever arrives first.
- `:Reset()` (empties the row; the next fill places the cards at once, no slides), `:Inspect()`, `:Destroy()`.
- `Roster.bake(screen) -> Frame?`: Top10 as authored template parts (nil when the Screen already has one).

## Template contract it binds (`Screen.Top10`)

- `Top10`: its design rect is read from its Position / Size / AnchorPoint under the Screen (1920 × 1080), so the template may
  put it anywhere; keep its `UIAspectRatioConstraint` (each card also gets a square constraint as a guard). Hidden while the
  big map is open (the top bar's live rule).
- `CardTemplate` (hidden), parts found by name at any depth: `Splat` (every `InkTint = true` ImageLabel is painted), `Gloss`
  (white), `Well` > `Avatar`, `Hit`, `Cross`, `Ring`, `Rank`, `Kills` (a TextLabel or a Frame { Shadow, Text }). A part it lacks
  is built at the drawn proportions, marked `HudNewRuntime` and removed on Destroy. The module lays out `Rank` and `Kills`
  itself (they move between the 1st card's look and the others'); the rest keeps its authored layout. Clones:
  `Card_<CombatantId>`.
- An import's numbered cards (`Card1`, `Card2` …) are art: hidden; `Card1` is the template when there's no `CardTemplate`.
- `Trophy`, `YouMark`: the template's, placed and sized every frame.
- Built at runtime only when missing (all `HudNewRuntime`): `Top10` (the same rect, ZIndex 4), `CardTemplate`, `Trophy`,
  `YouMark`; and always the `RosterFx` layer (Goo Fx sprays and sparkles).
- ZIndex inside Top10: cards 3-12 by place (1st on top, so a climber slides over the cards it passes), Trophy 20, YouMark 21,
  RosterFx 30.
- Switches read: `Screen.GooFx` (false = no sprays or sparkles, D26), `Screen.PhoneLayout` (false = 10 cards on touch too).

## Art (`Roster.Art`, from build/import art/uploads.json → assets.json "art")

- `CardSplat` = `rbxassetid://96231486063383` (CardSplat_tint, InkTint grey, Figma 1189:355; 276 px = 138 design px around the
  1st card's 136, so drawn at `Roster.ArtScale` = 138/136 of the card box).
- `CardGloss` = `rbxassetid://105910795754878` (CardSplat_gloss, white).
- `Trophy` = `rbxassetid://72810883155034` (import R36, 84 × 88 px = 42 × 44 design px, its hard drop shadow baked in;
  `Roster.TrophySize`).

## Motion (PLAN §5, every number from the preview)

- Order (D6): `store:Participants()` through `KillBarModel.rank(list, localId, slots)` (kills, fewer deaths, more assists,
  the name). Top 10; below 10th the 10th card is you with your real place ("13th"); ranks "1st" (the trophy, no label),
  "2nd" … "10th". Re-ranked only when `store.RosterVersion` changes.
- Size (§2b): the frame's row (slot 1 at x 690, slot 2 at 792, 88.8 apart, centred: `(n - 7) × 44.4` to the left; cards 136 /
  118 px at y 226.5) scaled ×0.85 toward (960, 176) and moved 15.4 px up (its top 12 px under the ×0.9 Points splats; the
  lead's Points bottom is y 148.6, the cards' centre line y 203.5).
- R1: cards pop 0 → 1.18 → 1 (0.28 s) from 1st outward, 0.05 s apart, 0.35 s after the cue; each rank label pops
  (0 → 1.25 → 1, 0.25 s) 0.08 s after its card; the trophy drops 40 px with outBack (0.35 s) and pops in at +0.3 s.
- R2: the killer's card ×1.12 (0.3 s), its kill count ×1.35 (0.32 s), 4 droplets in its ink (dist 0.8-1.3, size 6-10 px,
  radius 39.1 px, gravity 600).
- R3: springs k 170 / c 26 (1/240 s steps); a card moving up hops 7 px (sin over 0.35 s); its rank flips over 0.2 s, showing
  the old place for the first 0.1 s; the 1st card's size eases 118 ↔ 136 (0.25 s).
- R4: on a new 1st the trophy flies from the old leader's card to the new one (0.45 s, inOutSine, 42 px arc, a full turn about
  a point 60 % down its box), lands with a ×1.2 bump (0.25 s) and two sparkles (14 px and 9 px, +0.08 s).
- R5: you slide to your place when you climb (the real 10th slides onto the last card); dropping back, the 10th card is you.
- R6: grey after a 0.12 s beat over 0.2 s (CSS grayscale 0.9 + brightness 0.75 on ink, gloss, labels, ▼; the headshot
  darkens to #6E6E78), ×0.86, droops 7° (your team left, others right), the cross stamps 1.7 → 1.
- R7: colour back over 0.25 s, the card pops 0.86 → 1.16 → 1 (0.35 s), a ring (the light ink) grows ×0.8 → ×1.45 and fades (0.4 s).
- R8: a new card is placed at its slot and pops (0 → 1.18 → 1, 0.3 s) unless the entrance still brings it in; a leaving card
  dries away (Goo.dry at ts 1.8: −15 %, fades) and is removed after 0.4 s.
- R9 (D29): `Device == "Touch"` → 6 cards (the top 5 + you), centred the same way.
- D7: your rank label is yellow #FFDE36 and a yellow ▼ bobs ±2 px (1.2 s) 2 px above your card, riding its droop and pose.

## Choices (the lead accepted 1-5 on 2026-10-21)

1. **The cross is Fredoka's "X"**, not ✕: Fredoka One has no U+2715 glyph (it drew nothing in Studio); "×" drew tiny; "X" fills
   the well like the live Trythis cards' cross (`captures/preview_glyphs.jpg`: 5th = "×", 8th = "X").
2. **The rank flip is a uniform squash**: Roblox text can't scale on one axis.
3. **The well flashes white for 0.12 s when its player loses HP** (`Roster.HitFlash = true`): the preview's `.hit` part, the
   live Trythis cards' T5 (without their shake). `Roster.HitFlash = false` turns it off.
4. **The top 10 hides while the big map is open** (the old top bar's rule).
5. **The trophy sparkles on every new 1st** (PLAN R4; the preview's `trophySparked` flag was never reset).
6. **Avatars**: `AvatarUserId`, else `UserId`, else an empty dark well (no silhouette glyph).
7. **The ▼ is drawn natively as the preview's 18 × 12 triangle** (`tools/patch_youmark.py`): the ▼ glyph rendered about 9 px
   wide (the drawing is 15 × 10 px at this scale). Each half of the triangle is a Frame cut by a hard `UIGradient` step at
   ±45°; a gradient's rotation works in the frame's own 0..1 space, so the cut runs corner to corner on any shape (checked in
   Studio, `captures/youmark_triangle_test.jpg`). Its edge is a dark copy 0.5 px larger and 1.5 px lower (80 %), the
   preview's hairline + hard shadow. A template's ▼ TextLabel would still work (its text colour is set instead).

## Checks

- `Hud/FinalRoster` (filtered, Edit mode): **TESTS PASSED: 18 passed, 0 failed, 0 skipped** (4.8 s, after the fade fix,
  against the re-baked draft). A fake Screen
  tree + a fake 8 v 8 Store on the spec's own clock, plus a detached copy of the real draft. Cases: the frame's numbers;
  parts built when the template has none + Destroy; the top 10 by kills in their inks with you 10th as "13th", yellow, ▼;
  the ▼ triangle (gold, greyed when you're splatted); phones 6 / PhoneLayout off; the entrance from 1st outward + the trophy drop; one spray per splat whichever comes first +
  GooFx off; splatted / respawn (grey, ×0.86, ±7°, cross, ring, first-sight grey); a climber's slide + hop + the trophy's
  arc + 2 sparkles; you climbing and dropping back; joins pop / leavers dry; the hit flash + the open map; a template's own
  Top10 (rect, completion, clean Destroy); an import's numbered cards; **`Roster.bake` makes authored parts the row binds**;
  **the Final template's own Top10 binds with nothing built** (10 cards, its own trophy, the row at y 203.5); Reset refills
  with no slides.
- Studio captures: `captures/baked_rest_triangle.jpg` (a copy of the re-baked Top10 with the real art, after the entrance:
  trophy, team inks, the splatted 8th with its X, yellow 13th + the triangle ▼); `captures/baked_rest.jpg` (the first bake, ▼
  glyph); `captures/preview_glyphs.jpg` (the cross test); `captures/preview_rest_v1.jpg`
  (the first look with stand-in art).

## Owed (live)

- A look on a phone and the lead's playtest: the entrance with HudMotion, real eliminations (spray once, grey, respawn ring), a
  new 1st's trophy jump.

## Rollback

Delete `GameplayHUDNew.Final.Roster` (and the spec), and `Screen.Top10` from the Final template: `Final` loads its children with
`optional`, so the other Final parts keep running without a top 10. The Trythis template (the live HUD today) never binds it.

## Change 2026-10-29: no glow / yellow, x1.15, the real top 10 (the user, on a live capture of the row)
> "Remove the glow around the player list ... & remove the yellow ..., it should just be the regular color like
> everything else" / "make the Player List a little bit bigger & it should also show however many players are in the
> server (If there is more than 10 players then it should just show the top 10 players"

- Your card has no glow and a white rank like the others. Its breathe stays: the 10-23 animation.
- The row is x1.15 (`Roster.Grow`) about the cards' centre line (y 203.5).
- One card per player, at most the real top 10. Below 10th you no longer take the 10th card; phones show the top 6.
- Switches on `Screen.Top10`: `YouHighlight` (glow + yellow) and `YouOnLast` (the 10th card as you), both false.
- Roster 66674 / 70161924, spec 45636 / 3071720391; Top10 rebaked. The announcement bars stayed where they were.
- Checked on screen 2026-10-29 23:29-23:42Z.
- Full record, tries, rollback and captures: `bigger/CHANGES.md`.
