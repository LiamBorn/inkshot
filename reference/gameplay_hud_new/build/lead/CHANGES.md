# GameplayHUDNew: LIVE in WIP (2026-10-16)

> "After this task listed above is done make it live, make sure to look at the plan and implement everything 1. Import
> the stuff from figma into studio 2. Go with all recommendations 3. Open up multiple worktrees to speed up the process"

**Status:** the Figma **GameplayHUDNew** frame (Splatoon UI › InkShot, group `965:1066`) is the live match HUD,
`StarterGui.UI.GameplayHUDScreen` (attributes `Layout = "GameplayHUDNew"`, `Version = "GameplayHUDNewV1"`). The GameplayNew
HUD is parked as `StarterGui.UI.Drafts.GameplayHUDScreen_GameplayNew`. Every plan decision takes its ★ recommendation or
the user's own call (`reference/gameplay_hud_new/PLAN.md` §9). Import record:
`reference/gameplay_hud_new_figma_export/` (planner params, fix_plan.py, make_inkable.py, the checks).

## How it is put together

- **One template, two binders** (the GameplayNew pattern). MatchHud keeps binding `Screens/GameplayScreen` (kill feed,
  crosshair + ink gauge, minimap card, toast, overlays, the KeyBar's device / open-map visibility). When the template
  says `Layout = "GameplayHUDNew"` it binds the new `Screens/GameplayHUDNew` into the `screens.GameplayNew` slot (so
  Step / Reset / Inspect / Destroy are unchanged); `Layout = "GameplayNew"` still binds GameplayNew. HudCallouts draws
  Countdown / Callout / SpecialPrompt and DamageArcs the IncomingShot arc on the same template.
- **No Figma Build copy was needed**: the user's frame was imported as drawn and C1–C16 were applied in the import's
  `fix_plan.py` (slot straightening, liquid, oversized pictures, number layer, tiers, texts) and `code/template_v3.lua`.
- **Team inks**: the Figma roster splats and Points cards are baked lime / pink. Each piece became a grey shading layer
  (tinted with the team's ink) plus a white `Gloss` child (never tinted), split per pixel by least squares
  (`make_inkable.py`); rebuilt in the Figma inks they match the art within 3 / 255. 30 pictures uploaded.

## What the HUD does (plan → built)

| Plan | Built |
|---|---|
| §3 held gun | the held slot springs to 110, the others to 100 (critically damped, no overshoot); the row keeps its right edge and 18 px gaps; the gun models (WeaponIcon) are oversized 120 % × 124 % and tilted −12°; the numbers sit on `GunSlots.Numbers` above every slot |
| §3 name + rarity (D1 A, D2 A, D3 A) | the held gun's name in its price tier's Figma look (Common / Uncommon / Rare / Epic / Legendary state layers), a 0.15 s cross-fade; tiers from `LoadoutModel.Tiers` |
| §4 abilities (D8 A, D9 A, D10 A) | X = the Special (its icon, its tier: Tidal Slam Rare / Ink Tempest Epic), G = the Ink Grenade (or the RPG: no cooldown), Z = Rain Cloud SOON; the dark liquid floods in on use and drains with the time left (wavy bumps, 3 bubbles), the number stamps every second, key 45 % / name 35 % while cooling, the icon comes back when ready; counted from `SpecialLockedUntil` / `GrenadeLockedUntil` (server session); a press while cooling or on Z shakes ±7 px and flashes red |
| §5 buttons | slots 1-3, X, G (a click = a quick throw), Z (shake), Score (toggle), Melee, Emote / Drop (InputController:PressEmote), Menu (Settings, cap K); clicks need Left Alt (the live rule) |
| §6 M1 intro | HudMotion's poses (Timer, ScoreL / ScoreR, Card1-10, Health, Weapons, Ability1-3, KeyBar, Feed, Goal, Mode) |
| M10 roster (D11 A) | 6 per team by kills, you always shown with your real rank; splats in the team ink; grey + X + 7° droop when splatted; kills punch; enemy HP only 4 s after a hit (live rule) with a pale trail |
| M11 Points + Leading! (D17 A) | team scores, your team left; on a score the splat squashes, its 4 droplets land from the middle, 8 ink droplets spray, the number punches ×1.38 with a wobble; Leading! at the leader's end (mirrored for the right side), hidden on a tie, in the leader's ink |
| M12 clock | yellow under 1:00, the clock red #ff4b4b in the last 10 s with a per-second punch (the countdown ring's red: callouts session) |
| M15 coin feed (D12 A) | [+5 Coins] Kill, [+3 Coins] Headshot / Assist, [+5 Coins] Dominating from MatchHud's KillRewards lines; lines stamp in at the bottom, older ones spring up 36 px, drip away after 3 s; the old "+5p" side feed stands down on this layout (CombatTextScreen:SetPointsFeedEnabled, callouts session) |
| M16 HP bar | Track / Trail / Fill = the bar's full shape, cropped by a UIGradient; the trail holds 0.35 s; lime above 80 % then the live yellow → red; the bar shakes on a hit; low-HP pulse |
| D13 version | "v<PlaceVersion> (BETA) • <country> • <ping>ms", once a second |
| D14 | Reload / Slide / Inspect / Lobby keep working with no hint |
| D16 | the "TDM 5v5 / First to 100!" line is gone (no Top.GameInfo) |
| D18 touch | gun row bottom centre, ability row above it, key hints and the weapon name hidden |
| D20 call-outs | MatchHud turns a CTF banner (FlagTaken / Captured / Dropped / Returned) into "<Ink> Took Your Flag!" etc. through `HudCallouts:TeamCallout` (callouts session), only on this layout |
| MAP card (C12) | the live minimap card moved onto the Figma card's spot (same design); the Figma copy removed |

## Parallel sessions (one Studio, `../CONTRACT.md`)

| Session | Record | What |
|---|---|---|
| server | `../server/CHANGES.md` | Special use lock 10 s (spawn 5 s), grenade 10 s + `GrenadeLockedUntil`; switches `SpecialConfig.Lock.UseSeconds`, `SubWeaponConfig.GrenadeCooldown = 0` |
| input | `../input/CHANGES.md` | Special on X (4 / Q freed), B drops the flag while carrying (`InputController.FlagCarry`), Menu hint K; switch `HudNewInput` on InputConfig |
| crosshair | `../crosshair/CHANGES.md` | reference-video soft edge, recharge bubbles, white / yellow / red hit tint; `CrosshairConfig.Switches` |
| feedborder | `../feedborder/CHANGES.md` | kill feed colours (gold / red / normal), hit goo + dropping ink on the enemy-ink border |
| callouts | `../callouts/CHANGES.md` | red countdown ring, the team call-out, the pink arc as drawn (NoTint), the PointsFeed switch |

## Code (Studio, checksum (h·31+byte) mod 2³²)

| Script | Was | Now |
|---|---|---|
| `…MatchHud.Screens.GameplayHUDNew` (new; playtest fixes; kill feed under the map; Leading at the roster end + last-place card; name glows sized to the text; the Figma HP bar, merged onto the LoadoutSelect session's ItemRarity version 79886 / 1314432439) | — | 82319 / 4193107034 |
| `…UIController.MatchHud` (+ the hit-goo hook for feedborder's `GameplayScreen:OnDamaged`) | 119216 / 4294099285 | 123322 / 600583338 |
| `…MatchHud.Store` (+ `GrenadeLockedUntil`) | 19175 / 4245949649 | 19664 / 61361296 |
| `…MatchHud.Screens.GameplayNew` (won't bind the new template) | 50347 / 1130232151 | 50515 / 3339071816 |
| `…MatchHud.HudKeycaps` (+ Emote / Menu caps: 16) | 21186 / 3092245589 | 21480 / 599523645 |
| `ServerStorage.DevTools.HudV1Template` (+ GameplayHUDNew branch) | 1093 / 4092646751 | 1203 / 4080057848 |

Template fixes on the live HUD: `code/fix1.lua` (Player shrunk to the HP bar; CoverParts keeps the older names), `code/fix2.lua` (the arc's `DW = 302`, `DH = 77`, `RingRadius = 67.5` for the callouts session's DamageArcs). `code/fix3.lua` (the in-ink border's drips: a copy of the death screen's `Border.Drips` as `EnemyInkBorder.Drips`, oozed by feedborder's HitInk). All three are mirrored in `template_v3.lua`.

Specs:

| Spec | Was | Now |
|---|---|---|
| `Tests.Hud.GameplayHUDNew.spec` (new, 11 cases) | — | 28792 / 515189027 |
| `Tests.Hud.HudRedesignCallouts.spec` (callouts session's; its two as-drawn arc cases set NoTint = true on their copy) | 54561 / 506272694 | 54807 / 2452969274 |
| `Tests.CrossPlatform.TouchLayout.spec` (steps GameplayHUDNew on its layout; + Abilities) | 40812 / 1328474205 | 41339 / 812030938 |
| `Tests.Hud.HudCues.spec` (Special X, 16 caps, per-layout caps) | 32391 / 2185857917 | 33598 / 179110387 |
| `Tests.Hud.HudText.spec` (Special X; the input session's hunks) | 7964 / 2896730196 | 8187 / 4156146463 |
| `Tests.Hud.CrosshairSettings.spec` (the crosshair session's soft-edge patch) | 29024 / 558299207 | 29437 / 2360355356 |

Local copies: `before/` (the pulls), `code/` (pushed), `pull/`. Builders: `code/template_v3.lua` (+ `template_v3.built.lua`
with the ink map), `code/swap.lua`, `code/rollback.lua`, `code/fix1.lua`, `code/smoke.lua`, `code/preview_open.lua`.

## Template

`code/template_v3.lua` built `Drafts.GameplayHUDScreen_HUDNew` from a clone of the live GameplayNew HUD:
- removed: Top, Player, GunSlots, WeaponName, KeyBar, Controls, Countdown, Callout, IncomingShot;
- added from the import: AllyPoints, EnemyPoints, Top, Leading, CoinFeed, Player, GunSlots (+ WeaponName, Numbers),
  Abilities, KeyBar, Version, Countdown (Count → Number), Callout (Team + Rest), IncomingShot (Frame) > Indicator (NoTint);
- kept, moved: Minimap onto the Figma MAP card, SpecialPrompt to y 432; kept: KillFeed, Crosshair, KillBanner, ToastSlot,
  EnemyInkBorder, EnemyHealthbar, Actions, ModeLabel, Overlays;
- 98 splat pictures in team ink; ability liquid = Clip > Liquid (CanvasGroup 25 %) > Cooldown + Wave (7 bumps) + 3
  Bubbles; KeyBar rows ImageButtons (Label + Keycap.Key); every anchor 0.5, 0.5; 1233 descendants.

`code/swap.lua` made it live (ScreenGui settings and switch attributes checked equal first); the quest banner's
CoverParts names the new top (GameplayNew's value kept in `CoverPartsGameplayNew`).

## Tests

- Smoke test (`code/smoke.lua`, Edit, FreshRequire): the new binder plus GameplayScreen / HudCallouts / DamageArcs /
  HudKeycaps bound to a copy of the template; every flow driven; no errors; nothing left after Destroy.
- Before the swap: Hud/GameplayHUDNew 8 / 0, Hud/GameplayNew 6 / 0, Hud/HudCues 18 / 0, Hud/HudText 8 / 0,
  Hud/CrosshairSettings 19 / 0.
- After the swap (neighbours): Hud 420 / 2 (feedborder's kill-feed colours and border timing: their spec parts),
  Quests 89 / 3 (CoverParts: fixed by fix1.lua), CrossPlatform 91 / 1 (TouchLayout vs the Player box: fixed by fix1.lua),
  SuperJump/Map 67 / 0, UIKit 128 / 1 (UiFxOoze tween timing: Studio not drawing), UI/Layout 9 / 0.

- Full suite after the swap + fix1 (22:1x): **5968 passed, 3 failed, 93 skipped**. The known two: Maps/TidewaterPlaza
  "TestingMap validates" (map geometry) and UIKit/UiFxOoze (tween timing under load). The third, Hud/HudRedesignAim:250
  (the enemy-ink border's landing scale), belongs to the feedborder session's border change: sent to it.
- After fix2 (the arc's DW / DH / RingRadius), one callouts case that assumed the old 216 px ring fails
  (HudRedesignCallouts:971): sent to the callouts session to read the Indicator's attributes.

## Live playtest (2026-10-16 evening, Studio drawing at ~2 fps)

A bot TDM round on Test Arena (Tangerine vs Cobalt), deployed through `RotationService.DevBridge "Deploy"` (the lobby
SPAWN opens the Equip frame). Captures: `captures/live_1_first_look.jpg`, `live_2_fixed_slots.jpg`,
`preview_cooldown.jpg`.
- The HUD binds (`Inspect().GameplayNew.Design = "GameplayHUDNew"`): roster splats, Points cards and Leading! in the
  match's real inks; kill feed under the roster; minimap card on the Figma spot; key hints (Menu K); version "• US •".
- **Found and fixed:**
  1. The gun slots flew off to infinity: the slot spring's explicit Euler step is unstable when `C × dt > 2` (the
     Studio client ran at ~2 fps, dt clamped to 0.05). Now the exact critically damped step (any dt), plus a guard.
  2. The ability key letters, ability names and the weapon name were invisible: their "authored" transparency was read
     on the first Step, which runs during UiScreens' fade-in (every transparency 1). Now snapshotted at bind; runtime
     clones (coin lines, spray drops) inherit their source's values.
  3. A CTF flag event already reached the new call-out live ("Cobalt … Flag Returned!"); the rest strings lost their
     leading space (TeamCallout spaces the two words itself).
  A new spec case replays both conditions (2 fps, a mid-fade first Step).
- After the fixes: slot 1 held at 110 (65 px at the 0.6 screen), the others 100; `WeaponController.DevBridge "Slot" 2`
  → the pistol held at 110, "Ink Pistol" in Common; **X** (a real key press) used Ink Tempest and the server's 10 s lock
  showed as "10" with the liquid at 94 %; Z shows SOON. A G key press never reached the game (ink stayed 100; Studio
  input), so the grenade cooldown was checked in the specs only. The playtest was stopped from Studio (not by the lead)
  before the last checks; the cooldown liquid was then captured in an Edit preview (X "6", 59 % full, key and name
  dimmed, icon hidden; the RPG on G named in Legendary gold).

## Final state (22:3x)

After fix3, the MatchHud hit-goo hook and both sessions' last pushes: **Hud 427 / 0 / 3**, **Quests 92 / 0 / 1**,
**CrossPlatform/TouchLayout 25 / 0**. The full suite before these last fixes was 5968 / 3 (TestingMap + UiFxOoze known; the
third, HudRedesignAim, was then fixed by feedborder: 11 / 0).

## Teleporting build request (2026-10-16, after the InkShot map went live)

- The kill feed sat under the new StageMapScreen's X close button: the binder now hides `Screen.KillFeed` while the map is
  open (GameplayScreen only fills its rows; nothing else sets the frame's Visible) and shows it again when it closes.
- "WeaponName stays over the map": on this layout the name is `GunSlots.WeaponName`, hidden with the gun row under the map.
  `code/mapcheck.lua` (Edit, the live template): shut → all shown; open → GunSlots, WeaponName, Abilities, Player,
  CoinFeed, Version and KillFeed hidden; shut → all back. Hud/GameplayHUDNew 9 / 0.

## User fixes (2026-10-16, 18:1x, from the user's screenshots)

> "Do these fixes 1. Move the "Leading" bar closer to the players score 2. Add another player slot next to #5 to show
> last place 3. Make the Weapon & Abilities Button look bigger (See 2nd image)" (the RIVALS reference)

1. **Leading!** sits beside the leading team's Points splat on its outer side (84 design px outside the card, y 222),
   mirrored for the right team (`GameplayHUDNew.leadSpot`); it used to sit at the screen's corners (cut off on the right).
2. **Last-place card** (`GameplayHUDNew.rosterSlots`): with 6+ players on a team, cards 1-5 are its top and the outermost
   card is always its last place with the real rank (#10 in a 10v10); the viewer stays on screen (ranked #6..#N-1 they
   take card 5 with their rank; last, the outermost card is theirs). With 5 players (5v5) #5 is the last place, so no
   sixth card shows.
3. **Bigger rows** (`code/fix4.lua`, mirrored in `template_v3.lua`; template attribute `BigRows = 1.25`): GunSlots x1.25
   from its bottom-right corner (1218-1880 x 883-1021), Abilities x1.25 from its bottom centre (718-1173), the gun
   pictures 130 % x 134 % of the slot (were 120 % x 124 %), the coin feed 70 px up, Leading's home beside the ally card.
- Specs: Hud/GameplayHUDNew 9 / 0 (new cases: the roster rule for 10 / 6 / 5 players and the viewer, the Leading spot),
  CrossPlatform/TouchLayout 25 / 0 (it now steps this binder, which moves the rows to the bottom centre on touch, and
  checks Abilities too), Hud/HudCues 18 / 0, Quests/QuestToast 11 / 0. Seen live in the user's playtest:
  `captures/live_3_fix4_big_rows.jpg`.
- Rollback of the sizes: `BigRows` marks it; re-run `template_v3.lua` without the fix4 block, or scale the two sections
  back by 0.8 from the same corners.

## Leading! at the end of the roster (2026-10-16, 18:2x)

> "The leading should show across the last player on the topbar … look at my image and where my mouse is, thats where it
> should be, and same with the opposite team" (the pointer at the bar's left end, past #5)

- The badge now sits at the outer end of the leading team's roster: just past its outermost shown card (#5 in a 5v5, the
  last-place card in bigger rounds), reaching 12 design px back over it, at the cards' height, across the bar's end;
  mirrored (and tilted the other way) for the right team. `placeLead` reads the real on-screen boxes (aspect locks, any
  screen) without the cards' / badge's poses, else the design rects (specs). Replaces the earlier spot beside the Points
  card. Template home: `code/fix5.lua` (222, 83), mirrored in `template_v3.lua`.
- Specs: Hud/GameplayHUDNew 9 / 0 (the spot checked on both sides, laid out or not), Hud/HudCues 18 / 0,
  CrossPlatform/TouchLayout 25 / 0. Edit previews: `captures/preview_leading_left.jpg`, `preview_leading_right.jpg`.

## The damage arc in the shooter's team ink (2026-10-16, 18:4x)

> "Make it so that the color of the of the incoming damage indicator is the color of the enemy team that is shooting at you"

- The Figma pink arc was split per pixel (least squares, as the splats) into grey shading + a white gloss: rebuilt in its
  own pink it matches within 0.2 / 255 (`captures/arc_team_inks.png`: pink, Tangerine, Cobalt, Lime). Uploads: shading
  `rbxassetid://102899816913544`, gloss `rbxassetid://102152112221791`.
- `code/fix6.lua` (mirrored in `template_v3.lua`): `IncomingShot.Indicator` = the shading, a `Shine` child = the gloss,
  `NoTint = false` (D21 B), `JellyPop = true` (the pop stays), DW / DH / RingRadius unchanged. No code change: DamageArcs
  already paints each arc in the colour MatchHud passes (`store:InkColor(attacker)`, the shooter's team ink) and keeps its
  `Shine` untinted.
- Specs: Hud/GameplayHUDNew 10 / 0 (new case: a Cobalt and a Tangerine shooter give Cobalt / Tangerine arcs, the gloss
  stays white), Hud/HudRedesignCallouts 18 / 0, Hud 427 / 1 (HudScreens' inspect key-cap bump, a tween timing case while
  Studio wasn't drawing; it passes alone).
- Rollback: `NoTint = true` on the Indicator gives the as-drawn pink back (with the Shine on top: also set the
  Indicator's Image back to `rbxassetid://117768724975517` and remove the Shine).

## Name glows sized to the text (2026-10-17)

> "Fix the background glow for the weapons name and ability name 1. Make sure the background glow gets scaled correctly
> to the name of the weapon & ability"

- Before: the weapon name's glow bar kept its Figma box (right-aligned, a fixed 34 px pad), so it sat ~23 px left of a
  short name and ran past a long one; the ability names' glows were never sized at all.
- Now `fitGlow` sizes every tier's `Bar` to the text as drawn: `TextBounds.X` + 16 design px on each side (`GlowPad`),
  scaled with the HUD (state height / design height: 29 for the weapon name, 15 for the ability names), centred on the
  text whatever its `TextXAlignment`. It runs whenever a name or tier is set (`showName`, `setTier`). The arithmetic is
  the pure `GameplayHUDNew.glowBox`.
- Specs: Hud/GameplayHUDNew 10 / 0 (`glowBox` checked on its own, and on a laid-out copy: the glow centred within 2 px
  of the text, width = text + 32·k). Edit preview: `captures/preview_name_glow.jpg`, zoom
  `captures/preview_name_glow_zoom.png` (Tidal Slam / Ink RPG / Rain Cloud, Ink Burst Rifle: text 985-1110, glow
  971-1123).
- Rollback: `GameplayHUDNew.GlowPad` changes the margin; deleting the two `fitGlow` calls gives the Figma boxes back.

## The Figma HP bar (2026-10-18)

> "Replace the health bar on the bottom left in the Gameplay HUD & change it to the new healthbar inside of figma"

- The source is the new GameplayHUDNew copy `1042:2`, Group 462 > **HP bar** (`1042:600`). It is 290.5 × 25.1 at (45, 984.2) of the 1920 × 1080 HUD,
  right under the MAP card, replacing the 400 × 50 picture bar.
- `code/fix7.lua` (Edit, live template; mirrored in `template_v3.lua`) draws it natively, so the fill keeps its round end
  as it shrinks and nothing is uploaded:
  - `Track`: a black pill (UICorner 0.5) with a 1.5 px black outer UIStroke.
  - `Trail`: the pale hit trail (GHOST at 0.5 transparency, so the white numbers stay readable over it).
  - `Fill`: a white pill with a UIGradient (rotation 90, #DAFA19 → #6AF105) and a 1.5 px white inner UIStroke at 40 %
    (BorderStrokePosition Inner).
  - `Cur / Slash / Max`: the same text frames, now 20 px (× 0.8), on the Figma spots. A `Glow` UIStroke (black, 0.45, 2 px)
    on each black `Shadow` copy stands in for Figma's 10 px black glow.
  - The Player section shrinks to the bar (AR 11.57).
- Binder: when `Player.Fill` is not a cropped picture, Fill and Trail are sized by width from the track's left edge.
  The fill's gradient comes from the pure `GameplayHUDNew.fillColors(fraction)`: the Figma lime at 80 % and up, then the
  HealthStops yellow → red below 60 % (as before), and it pulses at critical health. Picture bars with a `Crop` still work.
  Inspect gains `Hp.Native` and `Hp.Width`.
- Specs:
  - Hud/GameplayHUDNew 11 / 0. The new case checks the rect vs Figma (within 0.6 px), the pills, gradient and strokes,
    `fillColors`, and that at 100 / 200 the fill is half width, left-anchored, round-ended and in the 50 % colours with
    the trail behind it.
  - CrossPlatform/TouchLayout 25 / 0, Hud/HudScreens 43 / 0, Quests/QuestToast 11 / 0.
  - Hud 443 / 1: Hud/DeathFlow's "a splat in a live round hides the HUD" failed once; it is MatchHud death detection,
    and 25 / 0 twice on its own.
- Edit previews: `captures/hpbar_compare.png` (Figma over Studio at 200, 130 and 40 HP), plus `preview_hpbar_*.jpg`.
- Rollback: `code/fix7_rollback.lua` puts back the picture bar parked as `Drafts.GameplayHUDScreen_PictureHpBar`. No
  code change is needed.

## The HP bar back in the old bar's box (2026-10-18)

> "Increase the size of the healthbar, and move it down more. 1. Make it the same size and position as the previous
> health bar"

- `code/fix8.lua` (Edit, live template; mirrored in `template_v3.lua`): the Figma bar takes the old picture bar's box,
  400 × 50 at (14, 971) of the 1920 × 1080 HUD (the Figma 965:1066 HP rectangle), touching the map card, outline included.
  That is a 2.5 px black outline around a 395 × 45 pill (Player section 16.5, 973.5, AR 8.78).
- Both outlines grow with the bar, 1.5 → 2.5 px (Figma's 1.5 px on its 25 px bar). The numbers go back to the old bar's
  size and spots (25 px: Cur 27, Slash 70, Max 83, read from `Drafts.GameplayHUDScreen_PictureHpBar`), and their Glow
  goes 2 → 2.5 px. No code change.
- Spec Hud/GameplayHUDNew 28792 / 515189027: the bar case expects the 395 × 45 pill at (16.5, 973.5) and an outline that
  reaches (14, 971) 400 wide. Hud/GameplayHUDNew 11 / 0, CrossPlatform/TouchLayout 25 / 0, Quests/QuestToast 11 / 0.
- Edit preview: `captures/hpbar_oldbox_compare.png` has a copy of the old bar right above the new one, same width,
  height and edges. Also `preview_hpbar_oldbox.jpg`.
- Rollback: fix7_rollback.lua (the picture bar). To get the smaller Figma spot back, run fix7.lua's numbers by hand.

## Rollback

- **HUD:** run `code/rollback.lua` (Edit). GameplayNew is live again, this template goes back to
  `Drafts.GameplayHUDScreen_HUDNew`, the quest banner's CoverParts come back. No code change.
- **Gameplay switches:** `SpecialConfig.Lock.UseSeconds = 5`; `SubWeaponConfig.GrenadeCooldown = 0`; InputConfig
  attribute `HudNewInput = false`; `CrosshairConfig.Switches.SoftEdge / Bubbles / HitTint = false`; the feedborder /
  callouts sessions' switches (their CHANGES.md).

## Not done / open

- The Edit-mode visual preview couldn't be captured (Studio was in the background); the live check is the playtest.
- Ability 2 (Rain Cloud) stays SOON: no ability exists yet; Z is read by the HUD only for the refused shake.
- The ability icons: the special's from the live slot 4, the grenade / RPG as gun models, Rain Cloud from the preview art.
