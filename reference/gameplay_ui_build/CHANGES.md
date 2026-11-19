# GameplayShowcase match HUD (FinalV5): LIVE in WIP (2026-11-18)

The request: "Now implement this plan within studio · 1. Make sure to re look at the video and match the gameplay UI ·
2. Implement the UI located within the plan within studio", for `../gameplay_ui_plan/PLAN.md`. Every decision is built as
chosen: D1–D29 ★, with D6 / D13 moot since round 3. Round 3 is built too: the ammo lives in the crosshair bar, the damage
numbers follow the video, and every font is Luckiest Guy.

How it was built:
- Five helper agents, one piece each, under the contract `CONTRACT.md`:
  - A hud
  - B cards
  - C crosshair
  - D damage
  - E round
- Each piece has its own record in `<piece>/CHANGES.md`.
- The lead did the art and the draft, verified every push in Studio, made the swap, fixed the specs, and wrote this
  record. Running notes are in `lead/NOTES.md`.

## What is live

- **The HUD.** `StarterGui.UI.GameplayHUDScreen` is now **FinalV5**:
  - It is the Figma NewInkShot board GameplayShowcase `2214:2339`, plus the page-level Quick Melee pill `2352:150`.
  - Its gui attribute is `Version = "FinalV5"`.
  - It is cloned from FinalV4 and rebuilt piece by piece.
- **The rollback.** The previous template (`Version = "FinalV4"`, the 11-09 GameplayShowcase build) is parked as
  `StarterGui.UI.Drafts.GameplayHUDScreen_FinalV4`.
- **What stays the same.** The screen name, Keys.UiScreens and the screen count are unchanged.
- **No dispatcher.** Every binder change is feature-detected on a part or attribute that only FinalV5 has, so FinalV4 still
  binds exactly as before. Each piece's spec has a "FinalV4 unchanged" case, and the old specs are pinned to the parked
  FinalV4. **The rollback is a template swap, with no code change.**
- **Damage numbers.** `CombatTextScreen` switches to the Video look by itself while the HUD beside it is FinalV5
  (`DamageNumbers.AutoVideo = true`). With FinalV4 it shows Pop.

| Decision | Built |
|---|---|
| D1 Duel round start | HUD stays on between rounds (`Screen.DuelReland = false` → `HudMotion:SetRelandHold`); the entrance plays at match start only |
| D2 clock | the number changes on the frame (`Timer.ClockRoll = false`); colours, last-10 s kick, overtime kept |
| D3 health bar | the board's slanted bar (`Screen.HealthBar`): the hit sets the number and green edge at once, the lost chunk white 0.3 s then fading 0.11 s, red missing part, regen rises 0.1 s linear; ≤ 30 % pulse; `Player` hidden |
| D4 hit feedback | red edge flash `Screen.HitFlash` (in 0.05 s, hold 0.12 s, out 0.26 s; a new hit restarts it); HitInk goo off (`EnemyInkBorder.HitGoo = false`); arrows, low-HP edges, contrast pulse kept |
| D5 overheal | left out |
| D7 kill feed | `KillFeed Enter = "Slide"` (row 40 px in + fade, 0.3 s Cubic Out; older rows step 0.2 s), `Rows = 4`, 8 s; moved to the board's spot above the new bar (`PositionV4` keeps the old one) |
| D8 switch mid-reload | the live rule: a switch cancels the reload; a holstered gun's card stays dark only if its magazine was empty; back in hand the auto-reload recedes it |
| D9 F pill | `Screen.QuickPill` "F Quick Melee": key from KeyHints (RS / R3 on a pad), a swing pops it (1.1 → 1, 0.22 s Back Out) and drains the cap over the melee cooldown; hidden on touch |
| D10 ability cards | live X / G / Z content, key badges under the cards (`Badge = true`), Z dimmed "SOON" |
| D11 weapon name | the class in capitals (ASSAULT RIFLE, PISTOL, GRENADE …) from `WeaponsModel.Classes` |
| D12 card pictures | the live 3-D renders with skins (`Cards._gun`), light board cards |
| D14 ROUND WON / LOST / DRAW | Duels only, new `GameplayHUDNew.RoundEnd` (hosted by Final.Roster): big word slams 2.4 → 1 in 0.14 s, small "ROUND" fades in; replaces the band's "ROUND OVER!" row |
| D15 MATCH POINT | at a RoundStart when a side needs one more round (and in sudden death): 1.3 → 1 in 0.15 s Back Out, holds 2.6 s; that start's "ROUND n" row is dropped |
| D16 round-end glow | `Overlays.RoundFlash` under the HUD: glow #1ED769 full 0.25 s → gone 1.4 s, streaks ×1.06 0.6 s, speed lines 10 % (WON only) |
| D17 top 10 during the words | fades out 0.15 s and back |
| D18 key pill row | hidden on this HUD (`KeyBar.Hidden = true`) |
| D19 your splats in the feed | dark strip, your name yellow #FFDE36 (`YouStrips = false`) |
| D20 hit marks | NewCrossHair hit marks unchanged; numbers per D26–D28 |
| D21 round-end countdown in the clock | left out |
| D22 card faces | the board's light cards (`GunSlots.CardLook = "Showcase"`, Cards' new PanelRow binder) |
| D23 low-HP edges | kept |
| D24 ammo bar idle | always on while a gun is held (`Crosshair.ArcAlways = true`) |
| D25 ammo bar look | one tick per round on the board's quarter ring (`Crosshair.ArcLook = "Ticks"`), lit from the bottom, the solid ring = the reload fill; **spent ticks + reload track in the video's dark look** (`AmmoBarLook = "Video"`, see Open) |
| D26 number colours | pink body (#FFDCEB → #F25A8A), cream → yellow headshot, by the latest hit |
| D27 eliminating hit | keeps its hit colour, pinned where the enemy fell |
| D28 running total | one upright total per enemy in Luckiest Guy: pop ×1.25 + white flash per hit, settles to ×0.65 and deepens, holds 1.5 s, fades 0.2 s |
| D29 fonts | every text on the template is Luckiest Guy (all 165 text objects, checked after the swap); runtime-made labels take the template's font (Announce, XPFeed, Coins, ServerStatus, HudCallouts, Roster, StripFeed); InkWarning's RELOAD / NO INK copy the template's labels |

Measured against the user's video (re-checked for the build, `source/motion_reference.mp4`, gameplay 1:48–4:18):
- the ammo ticks, one per shot, refilling as one solid bar from the bottom (frames 2:02.95–2:07.7, `lead/video_arc_check.jpg`);
- the damage numbers' running totals and colours (2:01.4–2:35, `damage/CHANGES.md`);
- the reload card receding from the bottom and the flat silhouette flash (2:07.2, `cards/CHANGES.md`);
- the round-end flash and slam;
- the kill-row slide.

The pieces' records list the frames.

## Code (checksum = (h*31+byte) % 2^32; every push verified in Studio by the lead)

| Script | Before | After | Piece |
|---|---|---|---|
| `MatchHud.Screens.GameplayHUDNew` | 69126 / 2611754077 | 86173 / 93227947 | A |
| `GameplayHUDNew.Trythis` | 52460 / 188653275 | 54267 / 2716350370 | A |
| `GameplayHUDNew.Final` | 36534 / 998270947 | 37053 / 1007957819 | A |
| `GameplayHUDNew.ServerStatus` | 18821 / 3578945920 | 19493 / 1840552531 | A |
| `MatchHud.HudMotion` | 14449 / 3916907438 | 15311 / 510546586 | A |
| `Final.Announce` | 118586 / 262679946 | 120153 / 4270145074 | A (fonts) |
| `Final.Coins` | 47136 / 3714271942 | 47666 / 2388434862 | A (fonts) |
| `Final.XPFeed` | 52696 / 1312951406 | 53319 / 2106413516 | A (fonts) |
| `GameplayHUDNew.Cards` | 58857 / 1570574898 | 88808 / 2395734415 | B |
| `MatchHud.Screens.CrosshairRig` | 94142 / 751885590 | 113345 / 3168007903 | C |
| `ReplicatedStorage.Shared.Config.CrosshairConfig` | 21228 / 2892894915 | 24592 / 3512692002 | C |
| `MatchHud.Screens.CombatTextScreen` | 102156 / 1293118163 | 119355 / 934681085 | D |
| `GameplayHUDNew.RoundEnd` | new | 25388 / 1569530526 | E |
| `GameplayScreen.HitInk` | 28501 / 1207056114 | 32414 / 2818326021 | E |
| `GameplayScreen.StripFeed` | 62109 / 3442996267 | 70014 / 408380361 | E |
| `MatchHud.Screens.HudCallouts` | 60550 / 3733859118 | 64404 / 4102118166 | E |
| `GameplayHUDNew.Final.Roster` | 67129 / 4175451668 | 72321 / 2240123517 | E |
| `MatchHud.Screens.GameplayScreen` | 107111 / 632580712 | 107953 / 2894237145 | E (2 hunks) + lead C1 |

- **Unchanged:** `MatchHud` (166381 / 2728395085) and `InkWarning` (6273 / 2975862384).
- **Lead C1** (`GameplayScreen`, 107630 / 2820394701 → 107953 / 2894237145): the rig's Step input gains `MagSize`,
  `ReloadEndsAt` and `ServerNow`. The bar then has the exact magazine (passives included) and the exact reload length.
- **Copies:** `<piece>/before/`, `<piece>/after/` and the exact hunks in `<piece>/code/`. Pre-build checksums are in
  `before/checksums_2026-11-18.txt`.

## Template (FinalV5)

The lead built the draft as a clone of FinalV4:
- `Version = "FinalV5"`, plus a `V5Note`;
- every label in Luckiest Guy (174 on the clone; 165 after the pieces' rebuilds, all Luckiest Guy);
- `KeyBar.Hidden = true`;
- the 13 art uploads (`art.json`; generator `import/prep_art.py`).

Each piece then rebuilt its parts with its own idempotent builder:

| Piece | Builder | What it built |
|---|---|---|
| A | `hud/template_hud.lua` | `Screen.HealthBar` (Outline / Missing / LastHit / Fill / Dots / Value, cut by ImageRect), `Screen.QuickPill`, the ability key badges, `Player` hidden, `Timer.ClockRoll`, `Screen.DuelReland` |
| B | `cards/code/template_cards.lua` | `Screen.GunSlots`: CardLook "Showcase", WeaponName, Bracket, Slot1–3 (Card + CardPose UIScale: SlotFrame, Loaded, Face + Strip, Empty + Cut, Flash, Render; Badge outside the card) |
| C | `crosshair/template_crosshair.lua` | Crosshair attributes only: `ArcLook = "Ticks"`, `ArcAlways`, `AmmoBarLook` (the bar is built at runtime) |
| E | in `round/` | `Screen.RoundEnd`, `Screen.HitFlash` (z 40), `Overlays.RoundFlash`, `EnemyInkBorder.HitGoo = false`, the KillFeed switches and its board spot |

Every GuiObject is AnchorPoint 0.5, 0.5. The template is aspect-locked in screen Scale, and the Scaler scales the strokes.

**The health bar on touch** was changed by the lead after the swap (see Verified):
- `TouchPosition` (0.104, 0, 0.125, 29) and `TouchSize` (0.181979, 0, 0.25, −64);
- piece A's first spot is kept as `TouchPositionA`.

| Art | Asset id | Art | Asset id |
|---|---|---|---|
| HealthOutline | 128290429315962 | SlotCardEmpty | 75843796966333 |
| HealthFill | 117094666792008 | Bracket | 140082200408743 |
| HealthDots | 104282723211688 | QuickPanel | 139250095300659 |
| SlotFrame | 113208646591112 | RoundGlow | 134295142178160 |
| SlotCardLoaded | 136432150610227 | RoundSpeedLines | 93583207684728 |
| HitFlash | 86572279402622 | RoundStreaks | 97189296848927 |
| AmmoRing | 89660530223561 | | |

## Specs (ServerStorage.Tests)

New specs:

| Spec | Bytes / checksum | Cases |
|---|---|---|
| `Hud/FinalV5Hud` | 23586 / 1580436524 | 12 |
| `Hud/FinalV5Cards` | 37103 / 3589818213 | 12 |
| `Hud/FinalV5Crosshair` | 34718 / 1463850930 | 21 |
| `Hud/FinalV5Damage` | 27922 / 445612452 | see `damage/CHANGES.md` |
| `Hud/FinalV5Round` | 34966 / 479828830 | see `round/CHANGES.md` |

These specs were retargeted so they keep testing what they were written for. FinalV5-only looks are tested by the new specs.

| Spec | Before | After | Change |
|---|---|---|---|
| `Hud/GameplayShowcase` | 30340 / 2497416874 | 30738 / 70177866 | template() also finds the parked FinalV4 |
| `Hud/FinalHud` | 29729 / 2759651855 | 30349 / 4116656802 | accepts FinalV5; LeftFrame vs `PositionV4`; the feed must end above `HealthBar` |
| `Hud/GameplayHUDNew` | — | 36050 / 422225532 | `v4Hud()`: the parked FinalV4 when live is FinalV5 |
| `Hud/StripFeed` | — | 49987 / 2326518012 | `v4Hud()` |
| `Hud/HudPolish` | — | 35407 / 1309900604 | `v4Hud()` |
| `Hud/HudRedesignAim` | — | 22277 / 1201063327 | `v4Hud()` |
| `Hud/CrosshairRig` | 73558 / 104128562 | 73712 / 3720736117 | S1: clears `ArcLook` on its copy (tests the ink arc) |
| `Hud/CrosshairNew` | 41707 / 78469837 | 42057 / 194413019 | S2: same |
| `Hud/GameplayHUDCards` | 89869 / 1190911034 | 90208 / 2545247567 | the live template only with the classic card look |
| `CrossPlatform/TouchLayout` | 54493 / 1584677543 | 55165 / 1844666468 | `layoutCards` skips "Showcase"; **SETTINGS now checked against the HUD too** |
| `SuperJump/Map/MapHint` | 17403 / 3762735213 | 17695 / 1436349667 | `layoutCards` skips "Showcase" |
| `Audit/Hud/GPress` | 8508 / 3596262909 | 8991 / 3428720712 | the parked FinalV4 (the G hint is hidden on V5) |
| `Hud/InspectPill` | 33437 / 2461390207 | 33820 / 4046506823 | the parked FinalV4 (the V pill is hidden on V5) |
| `Hud/HudScreens` | 87152 / 604645113 | 87360 / 225331600 | the feed's `Rows` attribute (4 on V5), else 5 |
| `Hud/HudOverlays` | 18575 / 899804326 | 18763 / 2836752441 | InkWarning font: Luckiest Guy on V5, Fredoka otherwise |

### Results

- Before the swap:
  - baseline `Hud/` 740 / 0 / 3;
  - the six retargeted specs 11 + 18 + 12 + 7 + 41 + 16 passed, 0 failed.
- After the swap, the first run:
  - `Hud/` 793 / 13;
  - CrossPlatform 91 / 1;
  - UIKit 142 / 3, the known pre-existing reduced-motion cases (the same 3 in earlier runs);
  - Audit/Hud 76 / 1;
  - SuperJump/Map 84 / 0.
- After the fixes:
  - CrossPlatform 92 / 0 / 1;
  - Audit/Hud/GPress 2 / 0;
  - Hud/InspectPill 13 / 0;
  - Hud/HudScreens 37 / 0;
  - Hud/FinalHud 6 / 0;
  - Hud/HudOverlays 12 / 0;
  - **Hud/FinalV5 (all five new specs) 66 / 0**;
  - SuperJump/Map 84 / 0.
- **Full suite** (after the fixes, 20:50–21:10 EST, with the screen locked): **9379 passed, 8 failed, 104 skipped**
  (1158 s). None of the 8 is in the HUD or touches it:
  - UIKit/UiFx ×2 and UIKit/UiFxOoze: the known pre-existing reduced-motion cases.
  - Lobby/LobbyDrips: the same reduced-motion kind, also known from earlier runs.
  - Lobby/LobbySpawnShine ×2: they sample a UiFx tween over real time. With the screen locked Studio draws 0 frames, so
    the sweep never moves (−1).
  - Foundation/Schema "oversized arrays" (0.26 s vs a 0.05 s limit) and Audit/Server/SoftShutdown (a teleport retry
    within a hold): timing cases in a throttled Studio.

## Verified

- **Every push:** checksum-verified in Studio by the lead. All 32 build scripts matched at 20:28 EST.
- **The health bar on touch (found by the swap run).** Piece A's spot (0.207, 0.335) put the bar over the touch SETTINGS
  button on every phone and tablet. The spec only checked INSPECT, so only 962 × 601 failed.
  - A probe measured all 21 viewports and found no single spot at the old size that cleared everything.
  - The bar now sits in the band between Roblox's top bar (58 px) and the map card, left-aligned with the card.
  - On short phones it is shrunk to fit that band. At 844 × 390 it is 108 × 34 px, 0.85 of its size.
  - It clears the map card, SETTINGS, INSPECT, EMOTE, BOARD, the stick and every HUD part with a 2 px gap, on all 21 sizes.
  - TouchLayout's INSPECT case now checks SETTINGS too.
- **Edit captures (after the screen unlocked at 23:03 EST; `captures/edit/`).** During the build the screen was locked, so
  the helpers checked offline (B text sizes, C a raster of the GUI state, E numbers). Then, in Studio:
  - `hudA_vs_board.jpg`: the HUD's layout matches the board (health bar, map, clock, streak, abilities, cards, the F pill).
    The feed and the crosshair in that copy are unbound template samples; the live Duel shows the real ones.
  - `cardsB_states.jpg`: all 11 card states (empty dark card, reload recede, the grey silhouette after it, switch, pad
    badges, the refused-slot red flash, grenade). `cardsB_rest_vs_board.png`: frames, name and badges line up with the
    board; the guns were 15–20 % smaller than its pictures, so the gun box was tuned (G1 below).
  - `crosshairC_states.jpg`: the 12 ammo-bar states. The Video look matches the video's arc: white ticks, the spent ones
    dark, a pink flash at empty, a solid white fill climbing the dark track while reloading.
  - `roundE_won.jpg` / `roundE_lost.jpg` / `roundE_matchpoint.jpg`: WON (teal, flash), LOST (red), MATCH POINT (two lines).
- **Live Duel (`captures/live/`, 04:15–04:24 UTC; Starter1v1 against a frozen bot; temporary server Script for hits,
  removed).** The first Duel ran out before the bot was frozen (the bot won 3–0). The second:
  - `01`: the HUD binds as FinalV5 at GO!: health bar, map, clock, F pill, the light cards with the held sniper.
  - `02`: a real sniper hit: "63" in pink beside the bot's head; the sniper's arc drops from 5 ticks to 4.
  - `03`: a 40 headshot (cream) and a 46 hit on you at once: the red edge flash, the bar 200 → 154 with the pale chunk.
  - `04`: ROUND WON with the green flash; the kill-feed row in Luckiest Guy with your name in yellow; the coin lines.
    **Found:** the "FIRST SPLAT" band dried under WON for about 0.6 s (fixed, F2).
  - `05`: round 2's WON at +1.4 s, alone. `06`: phone layout (bar above the map card, the card row bottom-centre).
  - `07`: pad layout (◀ ▲ ▶ badges, RS Quick Melee, Y / B ability badges) and MATCH POINT live at round 5.
    **Found:** the "ROUND 5" stamp's splat covered "POINT" (fixed, F1). MATCH POINT was also set at round 3's start.
  - Logs: no HUD errors. The Studio test profile gained 500 XP + 93 coins; nothing was spent.
  - Not seen live: a card's reload recede (the sniper fires once per scripted trigger; the Edit preview has it), ROUND
    LOST / DRAW (Edit preview), a full 4-row feed, a TDM. The Settings session needed Edit mode, so the slot was kept short.
- **Video comparison (`captures/live/video_vs_live.jpg`):** the pink body number and cream headshot number, the red edge
  flash and the bar's chunk, ROUND WON with its green flash match the video's moments. Two differences are your calls:
  the video's numbers float higher (the open spot call), and its MATCH POINT is a red band (you chose the two-line look,
  D15).

## Lead fixes after the live checks (2026-11-18, 04:25–04:35 UTC)

The hunks are in `lead/fix/make_fix.py`; copies in `lead/before/` and `lead/after/`. Every push was checked by checksum
before and after, with a compile check.

| Script / part | Before | After | Fix |
|---|---|---|---|
| `GameplayHUDNew.RoundEnd` | 25388 / 1569530526 | 26473 / 2318926051 | **F1** MATCH POINT waits `RoundEnd.PointDelay` (2.2 s) after its RoundStart: MatchTripController's "ROUND n" stamp (ROUND n, GO! after 1.15 s, held 0.85 s, then dried) used to cover "POINT". A RoundOver during the wait drops it; `Inspect().PointAt` shows the wait |
| `GameplayHUDNew.Final.Announce` | 120153 / 4270145074 | 120593 / 227189812 | **F2** while the round-end words show (`RoundEndSpot`), a band row they cut goes at once (no 0.64 s dry-away under WON) and is not queued to come back after them. Other call-outs cut as before |
| `Tests.Hud["FinalV5Round.spec"]` | 34966 / 479828830 | 35662 / 2622596343 | the MATCH POINT case steps past the wait, checks nothing shows during it, and a RoundOver during it |
| `Tests.Hud["FinalAnnounce.spec"]` | 81407 / 3057624805 | 82800 / 1778486704 | + one case: a row cut by the round-end words goes at once and doesn't come back |
| Template `Screen.GunSlots` | `GunPanel` / `GunPanelSize` unset (code box 60.5, 52, 108 × 74, −6°) | `GunPanel` (61.5, 46, −6), `GunPanelSize` (132, 90) | **G1** the guns at the board's size: three boxes compared at 2× against the board (`captures/edit/cardsB_guntune_compare.jpg`); the rifle and pistol now match, the grenade is a little smaller |

Tests after the fixes: `Hud/FinalV5` 66 / 0, `Hud/FinalAnnounce` 30 / 0, `Hud/GameplayHUDCards` 20 / 0,
`Hud/GameplayHUDNew` 11 / 0. The whole `Hud/` filter: **807 passed, 0 failed, 3 skipped** (the same 3 skips as
the pre-build baseline), 04:33–04:38 UTC.

## Rollback

- **`rollback.lua`** (976 bytes / 4156757650), pasted inline in Edit:
  - it parks FinalV5 as `Drafts.GameplayHUDScreen_FinalV5` and puts FinalV4 back live;
  - no code change: FinalV4 binds the 11-09 HUD exactly as before;
  - the damage numbers follow it back to Pop by themselves.
- **`swap.lua`** (1186 bytes / 2812924391) redoes the swap.
- **Partial rollbacks on the FinalV5 template:**
  - `Crosshair.AmmoBarLook = "Plan"` gives the plan's white 22 % spent ticks; removing `ArcLook` brings the ink arc back;
  - `DamageNumbers.AutoVideo = false` (CombatTextScreen) keeps Pop numbers on FinalV5;
  - `KillFeed.Enter` set to nil gives the live entrance;
  - `Timer.ClockRoll = true` brings the clock roll back;
  - `Screen.DuelReland = true` replays the entrance every round;
  - `EnemyInkBorder.HitGoo = true` brings the goo back.

## Not done / open

- **Not published.** Everything is in the WIP place only.
- **The user's calls** (each one switch away):
  - **Ammo bar look: built as the video ("Video": dark spent ticks and a dark reload track).** The plan said white 22 %.
    The video shows dark ticks (measured 2:03.1 and 2:04.9–2:07.0). "Plan" switches back.
  - **Damage-number spot:** kept at the user's 11-07 shoulder spot. The video's numbers float higher, above-right of the
    head. `CombatTextScreen.Pop.Place = "AboveRight"` moves them.
  - **Cards:**
    - `GhostColor` #929292: the video's flat silhouette; the plan preview drew #D6D6D6.
    - Idle guns stay solid: `IdleGunFade = 0`.
    - The soft gun shadow is kept.
    - The gun box is tuned to the board (G1); the `GunPanel` / `GunPanelSize` attributes on `GunSlots` change it live.
  - **Health bar on touch:** above the map card, not beside it (the touch SETTINGS / INSPECT buttons are beside it).
- **D29 fonts left as they were.** CombatTextScreen's rollback labels (WhiteHit / GoldHit / RedHit / InkHit) and the
  PointsFeed rows stay FredokaOne. They never show on FinalV5.
- **Still to see live:** a TDM (the 4-row feed full, a card's reload recede in play, damage-number linger), ROUND LOST
  / DRAW in a real Duel, F1 and F2 in play (both covered by specs), and real touch / pad devices.
- **F2 drops the round's last kill-feat line in a Duel** ("FIRST SPLAT", "DOUBLE SPLAT"): ROUND WON takes its place, as in
  the video. Removing the `roundEnd` branch in Announce's `stepStack` brings the old give-way back.
- **Other sessions' edits after this record:** the Settings (NewInkShot) build said at 04:25 UTC that it is adding
  settings readers to `MatchHud`, `GameplayScreen`, `CombatTextScreen` and `CrosshairRig`. At 04:36 UTC all four still
  matched the table above; re-read their checksums before relying on them.
