# Gameplay UI (GameplayShowcase) in Roblox: look, motion and scaling plan

**BUILT + LIVE in WIP (2026-11-18):** `StarterGui.UI.GameplayHUDScreen` is now `Version = "FinalV5"`, this plan with every ★ and
round 3. FinalV4 is parked as the rollback (`Drafts.GameplayHUDScreen_FinalV4`, `rollback.lua`). Not published. Record:
`../gameplay_ui_build/CHANGES.md`. One change from §6: on touch the health bar sits **above** the map card, because the touch
SETTINGS / INSPECT buttons are beside it. After the live Duel (same night) two timings changed from §5: MATCH POINT (M19)
pops 2.2 s after the round start, once the "ROUND n" stamp and GO! have gone; and a band row cut by the round-end words
goes at once instead of drying under WON.

2026-11-18 · plan (written before the build). **★ picks applied (2026-11-18, the user: "Apply the ★ picks"): D1–D23 all chosen; the Figma board carries them.**
**Round 3 (2026-11-18): the ammo moved into the crosshair bar, the damage numbers follow the video in Luckiest Guy, every HUD
font is Luckiest Guy (section "Round 3" below). D24–D29 ★ chosen the same day: every decision is now chosen.**

**Plan page:** https://claude.ai/artifact/FEKPNkvxZ1wwtDMcWunjvn (private; videos + stills from `page/`).

**Figma** (Splatoon UI `6bTQxv11dp3IMSu63qjgwm` → NewInkShot `2214:918`):
- **GameplayShowcase** `2214:2339` (GROUP, 1920 × 1080) = the live match HUD (FinalV4) plus the parts the user brought in from
  the reference video on 11-18: **Health Bar** `2352:83` (slanted bar, "180", red missing chunk, hidden overheal strip),
  **Weapon Panel** `2352:101` (big count "4 | ∞", "ASSAULT RIFLE", the selection bracket, three slot cards keyed 1 / 2 / 3),
  **Announcement / Notification** `2352:156` ("ROUND" / "WON"), and the kill feed in Luckiest Guy (11-18).
- **Quick Utility** pill `2352:150` sits on the page over the board (not in the group): the import must take it in (§7).
- Art for the round-end flash: the Round Won board's flash group `2344:28` (Match HUD States, 11-18).

**Motion reference:** the user's recording `20261115-1740-51.1694681.mp4`, copied to `source/motion_reference.mp4`
(1918 × 1078, 30 fps, 6:36). The gameplay is 1:48 – 4:18: a 1v1 tutorial duel of five rounds. Frame sheets: `source/frames/`.

**Code map:** `code_map/CODE_MAP.md` (read-only, from the 11-14 whole-place snapshot; Studio was closed).

**Videos** (`videos/`, 1920 × 1080 at 30 fps, rendered from `preview/` with the real Figma art and Roblox's own fonts):

| Video | What it shows |
|---|---|
| `tour.mp4` (21 s) | A Duel round: the HUD on as the SPAWN wipe opens → firing → getting hit + regen → empty + reload → switch (the reload is cancelled) → the splat → **ROUND WON** → wipe → **MATCH POINT** → ability, F pill, top-up, a last hit |
| `compare.mp4` (11.6 s) + `compare_halfspeed.mp4` (23 s) | **Your video on the left, this plan on the right**, the same moments at the same time: hit / empty / reload, switch while empty, ROUND WON, and the damage numbers zoomed (2:31.4) |
| `damage.mp4` (10 s) + `damage_halfspeed.mp4` (20 s) | Round 3: the damage numbers up close: pink body hits, cream → yellow headshots, the pop with its white flash, the settle, the fade, the splat (pinned), a new enemy |
| `health.mp4` (8.8 s) | The health bar: hits (white → red), regen, big hits, regen to full (no overheal: D5) |
| `weapon.mp4` (16.6 s) | The weapon panel (name only) + the crosshair ammo bar: firing (a tick per shot), top-up, empty, reload fill + done flash, switches (12 ticks for the pistol), a switch during a reload, the grenade slot (solid ink arc), the F pill |
| `roundwon.mp4` (12 s) + `roundwon_halfspeed.mp4` | ROUND WON with the flash and streaks, the wipe, MATCH POINT, ROUND LOST |
| `feeds.mp4` (9 s) | The kill feed rows in Luckiest Guy entering, stepping up and leaving, the XP feed, the kill counter |
| `scaling.mp4` (14 s) | The same HUD on PC 16:9, ultrawide 21:9, tablet 4:3, phone (touch) and console / TV (title-safe) |

Every number in this plan is the value the videos use.

## ★ picks applied (added 2026-11-18, the user: "Apply the ★ picks")

Every ★ in §8 is now **chosen**. What changed:

**Figma, GameplayShowcase `2214:2339`** (edited in place; 45 layers changed, 6 hidden layers added, nothing deleted; the
group is still exactly 1920 × 1080 at the same spot):

| Pick | In the board |
|---|---|
| D12 your guns' pictures | the slot cards show the WEAPONS screen's own pictures (Ink AK, Ink Pistol, Ink Grenade; same image hashes as Thumb 1–3 `2214:936` / `950` / `956`); slot 3 renamed "Slot 3 · Utility (Ink Grenade)", its picture box made the pistol's square (73.9 px) |
| copy fix: one state at a time | slot 1 shows its **loaded** card (the empty-state card stays, hidden), the white frame's glow is back on, its badge reads 4 (matches the count) |
| D9 Quick Melee | the F pill (`2352:150`, now "Quick Melee (F)") reads "Quick Melee" |
| D10 X / G / Z | the ability cards' keys read X / G / Z; names Tidal Slam / Ink Grenade / Rain Cloud (every tier copy); Z is dimmed to 60 % with "SOON" and no liquid; the groups are renamed "Ability X · Tidal Slam" … |
| copy fix: live payouts | XP lines "[+5 Coins] Kill" / "[+3 Coins] Headshot", each icon kept beside its words |
| D14 / D15 | hidden copies beside the announcement: "ROUND LOST" (red), "ROUND DRAW" (grey), "MATCH POINT" (`2393:2`, `2393:5`, `2393:8`); the original is renamed "· ROUND WON" |
| D16 + E3 / E4 | "Round Flash (E3 / E4 · hidden · under the HUD)" `2393:11`: the Round Won board's glow, speed lines and streaks in a 1920 × 1080 clip, second from the bottom |
| D4 + E1 | "Hit Flash (E1 · red edge flash · hidden)" `2393:26` on top: the radial red edge (0 → 45 % → 82 %) |
| D5 | the overheal group stays hidden |

Board check after the picks: Figma's render vs the preview's game still, mean difference 5.9 / 255 (the XP feed draws at
the live ×1.25; the F pill sits outside the group, so Figma's render leaves it out).

**Preview + videos:** the ability row shows Z as "SOON" and the at-rest XP lines the live payouts; the health video ends
after the regen (the overheal part is gone with D5). All 9 videos re-rendered; the first ones are in `videos/v2_before_picks/`
(and `page/stills_before_picks/`).

## Round 3: ammo in the crosshair, damage numbers like the video, Luckiest Guy everywhere (added 2026-11-18)

The user: "Remove and polish within the plan · 1. Remove the ammo on the bottom right, just leave the name · 2. The ammo will
be shown from the ammo bar within the crossair · 3. Change the damage for shooting an enemy to be the same font as everything
within the frame Lucky Guy (Have the animation and color be the same as within the video) · 4. Check over all the fonts within
the UI and change it to Lucky Guy".

**1 · The bottom-right ammo is gone, the name stays.** The big count, its divider and the ∞ are hidden; so are the ammo badges
on the cards (they were ammo too). The weapon name ("ASSAULT RIFLE"), the selection bracket, the three cards, their keys and
the F pill stay where they are. Nothing deleted in Figma (hidden layers, renamed "… (hidden · ammo is the crosshair bar)").
Switches `GunSlots.AmmoCount` / `GunSlots.AmmoBadges` (both false). Moot since today: D6 (∞), D13 (badges), the "count and card
agree" copy fix.

**2 · The ammo bar in the crosshair** (the board's quarter ring right-below the crosshair, centre 963, 541, r 56.4–64.8). Your
video draws this bar as a row of ticks, one per round (2:02.9), and refills it as one solid bar from the bottom during a reload
(2:04.6–2:07.0), then shows the ticks again. The plan does the same with your game's numbers:

| State | The bar | Roblox |
|---|---|---|
| Loaded | one tick per round of the held gun (AK 30, Burst 24, Pistol 12, Shotgun 6, Sniper 5, RPG 1), lit from the bottom end: white 95 %; spent ticks stay as white 22 % | `MagSize` Frames on the ring (Rotation per tick), lit count = `Ammo` |
| A shot (M6) | the top lit tick goes dim at once | instant |
| Top-up (M6b, live) | ticks light up again one by one | every reload ÷ magazine s |
| Low (≤ 25 %, live) | the lit ticks pulse toward red | live CrosshairRig rule |
| Empty (M7) | every tick dim, one pink flash `#F43476` (0.45 s Quad Out) | — |
| Reload (M8) | the ticks hide (0.08 s); the drawn solid ring grows from the bottom to full over the reload, Linear (AK 1.6 s) | `ReloadEndsAt` |
| Reload done (M9) | the solid ring is replaced by all ticks lit, the bar pops ×1.06 → 1 (0.22 s Quad Out) | — |
| Switch (M10) | the bar rebuilds for the new gun's magazine at once | — |
| Utility (grenade / RPG) | one solid ring = the ink tank (live) | live |
| Idle | the bar stays on while a gun is held (D24) — it is the only ammo readout now | — |

Figma: a new group "Ammo Bar · 30 ticks (one per round …)" (`2396:32`, 30 tick vectors, all lit) in the Crosshair frame; the
drawn solid ring `2352:167` is kept, hidden, as "Ammo Bar · Reload Fill".

**3 · Damage numbers like the video, in Luckiest Guy.** Measured frame by frame (2:01.4–2:35, see `source/frames/dmg11_*`,
`dmgcol/`):

| Moment | The video | The plan (Roblox) |
|---|---|---|
| What it shows | one running total per enemy, above-right of its head; no stack, no tilt | the same; `DamageNumbers.Stack = false` (the live running-total mode), Tilt 0 |
| Colour | the latest hit decides: body hits (+12) **pink**, headshots (+24) **cream → yellow**; dark outline; a deeper edge lower-left | body fill `#FFDCEB` → `#F25A8A`, edge `#D8336A`, outline `#3A1519`; headshot fill `#FFF8E0` → `#F7E07A`, edge `#E8B83A`, outline `#3A2A14` (UIGradient Rotation 225 + UIStroke 3 px) |
| A hit | the number changes at once and pops, flashing white at the peak | ×1 → ×1.25 in 0.03 s, back to ×1 in 0.12 s Quad Out; fill white held 0.05 s, back in 0.08 s Quad Out |
| No new hit | after ~0.15 s it shrinks to ~⅔ and its colour deepens | UIScale → 0.65 in 0.25 s Quad Out (from +0.15 s); fill → its aged colour in 0.35 s Linear (from +0.12 s) |
| Life | stays ~1.5 s after the last hit, small | hold 1.5 s, then Transparency → 1 in 0.2 s Quad Out |
| The splat | the last total stays where the enemy fell, in its hit colour (no red) | pinned (live), keeps the hit colour (D27) |
| Font | a heavy rounded face | **Luckiest Guy** (`Enum.Font.LuckiestGuy`), live world size kept (1.5 studs, 30–74 px at 1080p) |

Figma: a hidden sample group "Damage Numbers (Luckiest Guy · video colours …)" (`2396:35`) with a pink "108" and a cream "132".

**4 · Every font in the HUD is Luckiest Guy.** On the board, 54 of 63 texts already were; these 9 were not and now are (each
fitted to its old ink box, the status row re-flowed from its right edge):

| Text | Was | Now |
|---|---|---|
| "M" key + "MAP" (map pill) | Fredoka Bold | Luckiest Guy |
| Server Status: region, ping, FPS, version | Montserrat ExtraBold | Luckiest Guy (the row keeps its right edge and gaps, ×0.99) |
| "F" key (Quick Melee pill) | Montserrat Bold | Luckiest Guy |
| Card ammo badges | Montserrat Black | Luckiest Guy (and hidden: point 1) |

In the game, the parts that are not on the board but live in the match HUD switch too: the damage numbers (FredokaOne), the kill
feed rows (live StripFeed FredokaOne → Luckiest Guy, as on the board since 11-18), the top-10 names, the announcement band words,
RELOAD / NO INK, the last-10-seconds countdown, the XP feed lines and the ability names. One rule for the build: every
TextLabel under `UI.GameplayHUDScreen` and `CombatTextScreen` uses `Enum.Font.LuckiestGuy` (D29).

**Reversals this round** (at the user's request, each behind a switch): the 11-07 stacked + tilted damage numbers → one running
total (`DamageNumbers.Stack = false`, `Tilt = 0`); the 11-06 colours white body / yellow head / red elimination → the video's
pink / cream-yellow, no red (`DamageNumbers.Look = "Video"`, "Pop" = rollback); FredokaOne → Luckiest Guy; the live team-ink
arc that fades after 2 s → the white per-round bar that stays on (`Crosshair.ArcLook = "Ticks"`, `ArcAlways`).

Videos re-rendered; the picks-round set is in `videos/v3_picks_with_ammo_count/`, its engine in `preview/v2_picks_engine/`.

**★ picks applied (2026-11-18, the user: "Apply the ★ picks"):** D24–D29 are chosen. The board, the preview and the videos
already showed every one of them, so nothing was redrawn or re-rendered; a read of the board confirmed it (still 1920 × 1080,
65 texts all Luckiest Guy, the count / divider / ∞ / badges hidden, the 30-tick bar on, the damage samples hidden).

---

## 1. What your video does (measured frame by frame)

All times are the video's clock (m:ss.ss). 30 fps, so ±0.033 s.

| Moment | What happens | Measured |
|---|---|---|
| Round start (1:48.27) | The card screen cuts away; the HUD is simply there | no slide, no fade (the pictures stream in later: asset loading, not design) |
| Clock tick (1:52.87) | The new number replaces the old on one frame | no roll, no punch |
| Firing (2:03.40 – 2:03.90) | The big count and the card's badge drop by one each shot, on the frame of the shot | no punch, no colour change until 0 |
| Empty (2:03.90) | The count turns pink; the card goes dark (≈ 80 % black); the gun picture greys out | instant |
| Reload (2:04.40 – 2:07.20) | ≈ 0.5 s after empty, the dark card recedes **from the bottom up**, steadily | ≈ 2.8 s linear (their rifle) |
| Reload done (2:07.20 – 2:07.80) | The count jumps to full; the gun picture flashes as a flat light silhouette, then its colour comes back | colour back over ≈ 0.5 s |
| Switch (4:00.77 – 4:00.90) | Name + count change on one frame; the new card grows to the selected size, the old one shrinks | ≈ 0.1 s; the holstered empty rifle shows a spinning reload badge (≈ 1 turn / 0.9 s) |
| Hit on health (2:02.97, 2:03.07) | The number changes at once; the lost part of the bar turns white (as wide as the damage), then red | white ≈ 0.4 s; the red stays (their game has no regen) |
| Hit flash (2:03.00 – 2:03.45) | A red vignette at the screen edges, over the HUD too | in ≈ 0.05 s, full ≈ 0.12 s, gone by ≈ 0.45 s |
| Overheal (2:26 →) | HP over 200 (220, 245) = a blue strip at the bar's end; hits shrink it and the edges flash **cyan** | as the red flash |
| Hits on the enemy (2:00.6 – 2:03.9) | 4 pink spikes at the crosshair's diagonals each hit; a running total over the enemy | spikes ≈ 0.15 s; the number pops each hit |
| Kill feed (3:10.67 – 3:11.00) | The pill slides in from ≈ 40 px and fades in | ≈ 0.3 s, holds until the round ends |
| ELIMINATED (3:10.60 – 3:11.40) | Two pink slash lines shoot across, the name tag pops | lines gone by ≈ 0.6 s |
| **ROUND WON** (2:41.93) | On **one frame**: the green edge glow at full, light streaks and speed lines, WON at ≈ ×2.5; WON slams down to its size | slam ≈ 0.13 s; glow holds ≈ 0.25 s, then fades, gone ≈ 1.65 s; streaks gone ≈ 0.7 s |
| | The round slot flashes white → red; the enemy avatar turns into a skull in a white frame | ≈ 0.15 s |
| | The timer becomes a 3 s countdown in tenths ("2.8 … 0.0") | |
| Between rounds (2:13.4 – 2:14.7) | A pixel-square dissolve to navy, a hold, a dissolve back | ≈ 1.3 s |
| MATCH POINT (3:35.7 – 3:39.4) | White words pop in big; a red slanted band slides in under them; hold; fade | band ≈ 0.1 s later; holds ≈ 3 s; fade ≈ 0.3 s |

**What it never does:** no panel slides in or bounces, no idle loops, no punches on numbers, no effect at low health. Motion
happens only when the state changes, and the big moments (a hit, the round end) land on a single frame. That is the pace
rule of this plan (§5).

## 2. Your earlier picks this plan keeps

- **11-18:** the kill feed in Luckiest Guy (all four rows); the board's health bar, weapon panel and ROUND WON (your newest picks).
- **11-09 (FinalV4 / GameplayShowcase build):** Server Status row, the Splat announcement band + its giggle, key pill H7 hover / H8 press splat.
- **11-06:** the XP feed ×1.25 (`XPFeed.Grow`). It stays ×1.25 in the game; the board draws it at Figma size (your 10-22 rule: "keep the Figma as it is").
- **11-06 / 11-07:** damage numbers "Pop" (white body, yellow headshot, red elimination; stacked, max 3, tilt −8°, right above the shoulder).
- **10-27:** NewCrossHair + its ink arc + its hit reactions (D31–D42).
- **10-21 / 10-16:** the abilities keep the live liquid cooldown and nothing else ("use the previous cooldown").
- **10-21:** the Points splats' S2 score motion with its 3 drips (the only drips you kept).
- **10-29:** top 10 ×1.15, the real top 10, no "you" highlight.
- **10-09 / 10-13:** the SPAWN splat wipe between screens and at respawn (the video's pixel dissolve is not used).
- **10-12:** Reduce Motion is ignored game-wide, so every motion here plays in the Player too.
- Map 40 px lower than Figma (clears Roblox's top-left buttons).

**Reversals (each behind a switch, each a decision in §8):**

| Earlier | Becomes | Why | Switch |
|---|---|---|---|
| 10-07: big ammo count off (`AmmoCount = false`) | ~~the board's count "30 \| ∞"~~ **back off since round 3** (the user: "Remove the ammo on the bottom right") | — | `AmmoCount` stays false |
| 10-21 C2: the clock rolls 22 px each tick | the number changes at once (D2) | the video | `Timer.ClockRoll` |
| Live HP bar: straight pill, "185/200", pale trail | the board's slanted bar, one number, red missing part (D3) | the board | `Player.Look = "Slant"` |
| Live gun cards: tier-coloured Frames faces | the board's light cards with the live 3-D gun (D22) | the board | `GunSlots.CardLook` |
| Live hit goo (`HitInk`, the shooter's ink on the facing edge) | the video's red edge flash (D4) | the video | `EnemyInkBorder.HitGoo` |
| Live kill feed enter (strip wipe, slide, » pop, stamp, shine), 5 rows | the video's whole-row slide, 4 rows (D7) | the video + the board | `KillFeed.Enter = "Slide"` |
| Live gold / red strips for your splats | the board's dark strip with your name in yellow (D19) | the board | `KillFeed.YouStrips` |
| Live key pill row (K / TAB / G / V) | hidden while this HUD is on (D18) | not on the board; the slot keys use that space | `KeyBar.Visible` |
| 11-07: damage numbers stacked (max 3) and tilted −8° | one running total, upright (round 3) | the user: "Have the animation and color be the same as within the video" | `DamageNumbers.Stack`, `Tilt` |
| 11-06: white body / yellow head / red elimination, FredokaOne | pink body / cream-yellow head, no red, Luckiest Guy (round 3) | the same | `DamageNumbers.Look = "Video"` |
| 10-21 / 10-27: the ink arc in team ink, fading 2 s after the last shot | white per-round ticks that stay on (round 3) | the user: "The ammo will be shown from the ammo bar within the crossair" | `Crosshair.ArcLook`, `ArcAlways` |

## 3. How it will look in Roblox

- **Fonts:** Luckiest Guy is built into Roblox (`Enum.Font.LuckiestGuy`), so every Luckiest Guy text stays live text at its
  Figma size. Since round 3 every text in the match HUD and the damage numbers uses it (D29); no Montserrat, Fredoka or
  FredokaOne is left.
- **Outlines:** UIStroke (`ApplyStrokeMode Contextual`) at the Figma width; drop shadows are a dark copy of the label 2 px
  lower (Roblox has no text shadow). WON's top-to-bottom gradient is a UIGradient on the label.
- **Shapes:** the slanted health bar, the white selected-card frame, the light / dark card faces, the bracket, the F pill and
  the kill-feed strips are uploaded pictures (9-slice where they stretch: the kill strips, the F pill).
- **The slanted fill:** Roblox can only clip rectangles, so the bar is three copies of the fill picture (green, red, white)
  stacked, each cut with a UIGradient transparency step at its edge (two keypoints 0.001 apart = a hard edge). Moving the
  step moves the edge, so the wedge keeps its shape at any HP.
- **Glows:** the round-end edge glow, speed lines and light streaks are full-screen pictures (exported from the Round Won
  board, `2344:28`); the hit flash is one radial picture tinted red.
- **The guns on the cards:** the live 3-D renders with the player's skin (`LobbyController.WeaponModels.icon`, as the cards
  do today); the "reload done" flash is a white silhouette copy of the same render.

**Screen tree** (changes only; everything else stays as live):

```
StarterGui.UI.GameplayHUDScreen        ScreenGui (live: IgnoreGuiInset, ScreenInsets DeviceSafeInsets), Version "Showcase"
└ Screen
  ├ Minimap, MapPill, ServerStatus, TagCounter, Timer (+ Mode), PointsL / PointsR, Top10   live (TL / TR / TC)
  ├ Announce.RoundEnd                     NEW  Small "ROUND|MATCH", Big "WON|LOST|DRAW|POINT"   anchor 0.5, 0.5 at (960.5, 274)
  ├ Crosshair                             live NewCrossHair + the ammo bar (round 3: MagSize ticks + the solid reload fill)
  ├ XPFeed, Abilities (X / G / Z)         live, the board's card look on the ability slots
  ├ KillFeed                              StripFeed restyled: the board's strips, Luckiest Guy, 4 rows
  ├ Player.Slant                          NEW  Outline, Fill (green), Missing (red), LastHit (white), Dots, Value
  ├ GunSlots.Panel                        NEW  WeaponName, Bracket, Slot1-3 { Frame, Card, Empty, Render, Ghost }, Keys 1-3
  │                                            (round 3: no Ammo / Divider / ∞ / Badge — the crosshair bar is the ammo)
  └ QuickPill                             NEW  "F  Quick Melee" + cooldown overlay
└ Overlays: HitFlash (NEW, E1), RoundFlash { Glow, SpeedLines, Streaks } (NEW, E3 / E4), LowHealthEdge, Top / BottomScrim (live)
```

**Copy fixes** (placeholders on the board → what the game shows):

| On the board | In the game | Why |
|---|---|---|
| "ASSAULT RIFLE" | the held gun's class in capitals: ASSAULT RIFLE, BURST RIFLE, SHOTGUN, SNIPER, PISTOL, LAUNCHER, GRENADE | class names exist (lobby `WeaponsModel.Classes`); D11 |
| The video's rifle / pistol / bat pictures | your guns' live 3-D renders (Ink AK, Ink Pistol, Ink Grenade / RPG) | the video's art is a placeholder |
| Slot 3 = a bat | slot 3 = your Utility (Ink Grenade or Ink RPG) | your third slot |
| "4" next to an empty, "0" card | moot since round 3: the count and the badges are gone; the crosshair bar shows the ammo | — |
| "F Quick Utility" | "F Quick Melee" | F already does Quick Melee; D9 |
| Ability cards "Assassin's Talon" ×3, keys 1 / 2 / 3 | X = your Special (Tidal Slam / Ink Tempest), G = Ink Grenade (or the RPG), Z = Rain Cloud "SOON" | 1 / 2 / 3 are the weapon keys; D10 |
| "POINTS 75" | the team score (round wins in Duels) | live |
| "TDM" | the live mode ("TDM", "DUEL", "CTF"…) | live |
| "+75 / +25 Coins" | the live payouts (+5 Kill, +3 Headshot, +5 Dominating, +3 Assist) | live |
| "Los Angeles · 62ms · 60 FPS · Version 0.41" | live Server Status | live |

## 4. The parts, one by one

| Part | Live today | Game field | Status |
|---|---|---|---|
| Slanted HP bar + number | `Screen.Player` (straight pill "Cur/Max") | Combatants `HP` / `MaxHP` (200) | 🆕 new art + binder look |
| Red missing part + white last hit | `Player.Trail` (pale, drains 1.3 bars/s) | same | 🆕 |
| Regen fill | live (fill rises with HP) | RegenDelay 1.3 s, 44 HP/s (120 in own ink) | ✅ rule live |
| Overheal strip (board, hidden) | none: HP caps at 200, no shield | — | 🔧 a new system (D5) |
| Big count "30" | hidden (`AmmoCount = false`) | `Ammo` (gun in hand) | removed (round 3): the crosshair bar shows it |
| "∞" | — (the ink tank pays reloads) | `Ink` / `InkPerRound` | 🆕 (D6) |
| Weapon name | `WeaponName` = item name | `ActiveSlot` + item class | 🆕 (D11) |
| Three slot cards | live card row (W1–W9) | `ActiveSlot`, `Weapons` | ✅ restyle |
| Ammo badge on each card | slot key only | — | removed (round 3) |
| Crosshair ammo bar, one tick per round | the live ink arc (a fill, team ink) | `Ammo`, `MagSize`, `Reloading`, `ReloadEndsAt` | 🆕 restyle of the live arc (round 3) |
| Reload fill on the card | W4 strip fill | `Reloading`, `ReloadEndsAt` | ✅ data, 🆕 look |
| Top-up (rounds tick back) | live, no HUD | `Arsenal.TopUp` (0.5 s, a round every reload / mag s) | ✅ |
| F pill | F = Quick Melee, no hint | MeleeConfig cooldown 0.9 s | 🆕 (D9) |
| ROUND WON / LOST / DRAW | Duels: "ROUND OVER!" band row | `Notify Banner` `RoundOver.WinnerTeamId` | 🆕 (Duels only, D14) |
| MATCH POINT | none | `Store.Match.TeamScores` vs `ScoreLimit − 1` | 🆕 (D15) |
| Kill feed | StripFeed, 5 rows × 8 s, FredokaOne | kill events | ✅ restyle (D7, Luckiest Guy) |
| Clock, points, kill counter, map, status, top 10, XP feed, abilities, crosshair, damage numbers | live | live | ✅ unchanged (except D2) |
| Hit flash | HitInk goo + arrows + contrast pulse | `DamageTaken` | 🆕 (D4) |

## 5. Motion: every tween

**Pace rule (from the video):** numbers change on the frame they happen (no rolls, no punches); panels never slide or
bounce; motion is kept for state changes: the white last-hit chunk (0.3 s), the hit flash (0.43 s), the switch resize
(0.12 s), the reload fill (the gun's reload time), the round-end slam (0.14 s) and its glow (1.65 s).

| # | Moment | What moves | TweenInfo (time, style, direction, delay) |
|---|---|---|---|
| M1 | Clock tick | the text is replaced on the tick | none (instant). `ClockRoll = true` = the live roll 0.2 s Cubic Out. Live colours stay: yellow from 1:00, red from 0:10, the last-10 s kick |
| M2 | Team score (live S2) | number punches ×1.38 + wobble, the splat squashes and flashes, drops + drips | live, unchanged |
| M3 | Kill counter (live) | count ×1.25 → 1 | live, unchanged |
| M4 | Hit on health | Value text set at once; Missing (red) edge set at once; LastHit (white) shown at once from the new HP to the old | LastHit: hold 0.3 s, then Transparency → 1 in 0.11 s Quad In |
| M5 | Regen | the green edge follows HP; the red shrinks with it | each HP update (0.1 s) → 0.1 s Linear; starts 1.3 s after the last hit, 44 HP/s |
| M6 | A shot | the crosshair bar's top lit tick goes dim (round 3; the count and badge are gone) | none (instant) |
| M6b | Top-up (live rule) | a tick lights up per round | instant per round, every reload ÷ magazine s (AK 0.053 s), from 0.5 s after the last shot |
| M7 | Empty | every tick dim + one pink flash `#F43476` (0.45 s Quad Out); Empty card Transparency 1 → 0; the gun render grey + 45 % see-through | instant; the reload starts 0.2 s later (live `AutoReloadDelay`) |
| M8 | Reload fill | the bar: ticks hide (0.08 s), the solid ring grows from the bottom to full; the Empty card's clip shrinks from the bottom up (Size.Y 1 → 0, anchored top) | the gun's reload time, Linear (AK 1.6, Burst 1.8, Shotgun 2.2, Sniper 2.4, Pistol 1.1, RPG 2.0 s) from `ReloadEndsAt` |
| M9 | Reload done | all ticks lit, the bar pops ×1.06 → 1; Ghost (white silhouette) shows on the card | bar 0.22 s Quad Out; Ghost: hold 0.12 s, then Transparency → 1 in 0.5 s Quad Out |
| M10 | Switch | name + count set at once; new card UIScale 0.82 → 1, old 1 → 0.82; frame looks cross-fade | 0.12 s Quad Out (cross-fade 0.08 s Quad Out) |
| M11 | F (Quick Melee) | pill UIScale 1.1 → 1; brightness flash; the cooldown shade drains top-down | 0.22 s Back Out; flash 0.3 s Quad Out; shade 0.9 s Linear |
| M12 | Crosshair hit (live) | lines pinch 14 % · ring flash · white (gold on headshots, red diamond on a splat) | live, unchanged |
| M13 | Ability use (live) | liquid floods 0.18 s, drains with the cooldown, count stamps ×1.35 each second, dip 0.93 → 1.06 → 1 | live, unchanged |
| M14 | The ammo bar (round 3) | one tick per round, lit from the bottom; red pulse when low (live); stays on while a gun is held; the utility shows the solid ink ring (live) | see "Round 3", point 2 |
| M15 | Kill feed row | the whole row: Position X −40 → 0 + fade in; older rows step up 35.7 px; leaves after 8 s | 0.3 s Cubic Out; step 0.2 s Cubic Out; leave X → −40.5 + fade 0.3 s Quad In |
| M16 | ROUND WON | Big "WON" UIScale 2.4 → 1; Small "ROUND" fades in | 0.14 s Quad In; Small 0.1 s Quad Out, delay 0.12 s |
| M17 | ROUND LOST / DRAW | the same slam, red (LOST) / grey (DRAW), no flash | as M16 |
| M18 | Round-end hold + exit | holds until the SPAWN wipe covers the screen, goes with it | instant under the cover |
| M19 | MATCH POINT | "MATCH" (small) + "POINT" (big) UIScale 1.3 → 1, hold, fade | 0.15 s Back Out; hold 2.6 s; fade 0.3 s Quad Out |
| M20 | Damage numbers (round 3, the video) | one running total in Luckiest Guy: pop ×1.25 with a white flash, settle ×0.65 + deeper colour, hold 1.5 s, fade 0.2 s; pink body, cream → yellow headshots | 0.03 s Quad Out up, 0.12 s Quad Out back; white 0.05 + 0.08 s; settle 0.25 s Quad Out from +0.15 s; colour 0.35 s Linear; fade 0.2 s Quad Out |

### 5a. Effects

| # | Effect | Where | Roblox |
|---|---|---|---|
| E1 | **Hit flash** | the whole screen edge, over the HUD (like the video) | `Overlays.HitFlash` radial picture `#FF283C`: Transparency 1 → 0 in 0.05 s Quad Out, hold 0.12 s, → 1 in 0.26 s Quad Out; one per hit (a new hit restarts it) |
| E2 | Overheal hit flash (cyan) | as E1 | only with overheal (D5) |
| E3 | **Round-end glow** | screen edges, under the HUD (D16) | `RoundFlash.Glow` (the board's radial green `#1ED769`, 0 → 60 % from r 0.78 to the corners): shown at once, hold 0.25 s, → 1 in 1.4 s Linear |
| E4 | **Speed lines + light streaks** | full screen, under the HUD | Streaks: shown at once, UIScale 1 → 1.06 in 0.6 s Quad Out, Transparency → 1 in 0.6 s Quad In (delay 0.08); SpeedLines: 10 % → gone in 0.8 s Quad Out (delay 0.1) |

**Left out on purpose:** the video's pixel dissolve between rounds (your SPAWN wipe stays), its 4 pink hit spikes and its
pink running total (your NewCrossHair and Pop numbers stay), the ELIMINATED callout (not on your board; your XP line, kill
feed and red number already mark the splat), the round-end timer countdown in tenths (D21), any idle motion.

### The Luau shape

One `GameplayShowcaseMotion` module holds this table as data (`Motion.M16 = { Time = 0.14, Style = "Quad", Direction =
"In", From = 2.4 }`), plus:

```lua
local function tween(obj, seconds, style, dir, goal, delaySeconds)
	local info = TweenInfo.new(seconds, Enum.EasingStyle[style], Enum.EasingDirection[dir], 0, false, delaySeconds or 0)
	local tw = TweenService:Create(obj, info, goal); tw:Play(); return tw
end
-- M16: the slam
bigScale.Scale = 2.4; tween(bigScale, 0.14, "Quad", "In", { Scale = 1 })
-- fades walk the part's descendants (no CanvasGroups, so text stays crisp), as the live HUD does (fadeTree)
```

## 6. Scaling: PC, console, tablet and phone

**Rule:** every part keeps its corner. Scale k = min(W / 1920, H / 1080); each part is anchored at its own corner / edge
(map top-left, status + kill counter top-right, clock + points + announcement top-centre, crosshair centre, XP feed +
abilities bottom-centre, kill feed + health bar bottom-left, weapon panel + F pill bottom-right). Full-screen effects
stretch to the screen.

| Device | Layout | What changes |
|---|---|---|
| PC 16:9 | the board exactly | — |
| Ultrawide 21:9 | corners spread to the screen corners, k by height | nothing scales up; the middle stays clear |
| Tablet 4:3 (touch, ≥ 500 pt) | k = W / 1920 (0.75), corners kept | the phone touch rules below |
| Phone 19.5:9 (844 × 390 pt) | canvas 1097 × 507; HUD parts ×0.42–0.62 of the board | health bar **top-left beside the map** (clears the thumbstick: fixes the live O2 overlap); kill feed under the kill counter (live `TouchPosition`); gun cards = the bottom-centre row (live `TouchSlots` 0.5, 0.925), tappable; ability cards above (live 0.5, 0.79); key badges hidden; the F pill becomes a touch button (live MELEE) |
| Console / TV | k × 0.92, 4 % title-safe inset | pad glyphs on the slot keys (d-pad ◀ ▲ ▶), X = Reload, Y = Special, B = Grenade, R3 = Melee; the F pill shows R3 |

**Gamepad:** d-pad left / up / right = slots 1 / 2 / 3 (RB cycles), X reload, Y special, B grenade, R3 melee (all live
binds). Nothing on this HUD takes focus.
**Touch:** a tap on a card switches (live); RELOAD / MELEE are the live touch buttons; hit areas ≥ 44 pt.

## 7. Building it (when you say go)

1. **Import** the board with `figma-roblox-ui-import --board` (GameplayShowcase `2214:2339` + the Quick Utility pill
   `2352:150`, which sits outside the group: move it into the group first, or import it as an extra part). Pictures: the
   bar wedge (3 fills), the card frame + faces, the bracket, the strips, the F pill, the round-flash set.
2. **Binder:** a new `Showcase` look behind the live facade (Version "Showcase"; FinalV4 parked in Drafts as the rollback),
   reusing GameplayHUDNew's binders: `stepPlayer` (Slant look), Cards (Panel look), StripFeed (Slide enter), Final (clock).
3. **Motion module** `GameplayShowcaseMotion` with §5 as data and the switches below.
4. **Small client work (🆕):** the ammo badges (`Arsenal.GetAmmo` getter), the class names, ROUND WON / LOST / DRAW +
   MATCH POINT from `RoundOver.WinnerTeamId` and `TeamScores`, the F pill + melee cooldown, the hit flash.
5. **New systems (🔧):** none for the ★ picks (overheal only if you pick D5's alternative; the holster reload only with
   D8's alternative).
6. **Go live** with `roblox-ui-go-live` (swap.lua / rollback.lua, specs, a live Duel playtest).
7. **Checks:** the importer's 11 sizes, Studio device + gamepad emulation, a Duel round end (WON, LOST, MATCH POINT),
   a reload cancelled by a switch, your Player (Reduce Motion on: everything still plays).

**Switches:** `AmmoCount`, `Timer.ClockRoll`, `Player.Look`, `GunSlots.CardLook`, `EnemyInkBorder.HitGoo`,
`KillFeed.Enter`, `KillFeed.YouStrips`, `KeyBar.Visible`, `Announce.RoundEnd`, `Overlays.HitFlash.Enabled`,
`RoundFlash.Enabled`.

## 8. Decisions (★ = recommended; **all chosen 2026-11-18**: D1–D23 with the first picks, D24–D29 after round 3; D6 / D13 moot; the videos show them)

| # | Question | ★ Recommendation | Other options |
|---|---|---|---|
| D1 | Round start in Duels | ★ the HUD stays on between rounds (the video); the live entrance plays only at match start | replay the entrance every round |
| D2 | Clock tick | ★ the number changes at once (the video) | keep the live 0.2 s roll (`ClockRoll`) |
| D3 | Health bar | ★ the board's slanted bar, one number, white last hit 0.3 s → red missing part; regen fills it back | keep the live straight pill + pale trail |
| D4 | Hit feedback on the screen | ★ the video's red edge flash (0.43 s); the HitInk goo off (`HitGoo`); arrows + low-HP edges stay | keep HitInk instead · both |
| D5 | Overheal strip | ★ leave out (your game caps HP at 200; the board's hidden group stays for later) | add overheal (a new server rule + buffs) |
| D6 | Reserve "∞" | **Moot since 2026-11-18 (round 3): the ∞ is removed with the count.** | — |
| D7 | Kill feed entry | ★ the video's whole-row slide (40 px + fade, 0.3 s), 4 rows, 8 s, live leave | keep the live enter (wipe, slide, » pop, stamp, shine), 5 rows |
| D8 | Switch during a reload | ★ your game's rule: the switch cancels it, the card stays dark, it reloads when back in hand | the video's: keeps reloading in the holster with a spinning badge (server rule change) |
| D9 | The F pill | ★ "F Quick Melee" (F already melees; 0.9 s refill) | rebind the grenade to F ("F Grenade") · drop the pill |
| D10 | Ability cards | ★ the live X / G / Z slots in the board's card look (keys X / G / Z) | as drawn (keys 1 / 2 / 3 clash with the weapon slots) |
| D11 | Weapon name | ★ the class in capitals ("ASSAULT RIFLE") | the item name ("INK AK") |
| D12 | Pictures on the cards | ★ the live 3-D renders with skins | flat thumbnails |
| D13 | Ammo badge on the cards you're not holding | **Moot since 2026-11-18 (round 3): the badges are removed.** | — |
| D14 | ROUND WON | ★ Duels only: WON (+ flash), LOST red, DRAW grey, replacing the band's "ROUND OVER!" row; other modes keep TIME'S UP! / FINISH! → MVP show | also a "VICTORY" at every match end |
| D15 | MATCH POINT | ★ Duels, when a side needs one more round; your two-line look | the video's red band (new art) |
| D16 | Round-end glow layer | ★ under the HUD (everything stays readable) | over the HUD edges like the video |
| D17 | Top 10 during ROUND WON | ★ fades out 0.15 s and back after | hide the top 10 in Duels |
| D18 | Key pill row (K / TAB / G / V) | ★ hidden while this HUD is on (not on the board; the slot keys use the space) | keep it under the cards |
| D19 | Your splats in the kill feed | ★ as drawn: dark strip, your name yellow | the live gold strip (and red when you're splatted) |
| D20 | Damage numbers + hit marks | ★ NewCrossHair hit marks stay; **the numbers follow the video since round 3** (D26–D28) | the video's pink spikes too |
| D21 | Round-end countdown in the clock (the video's "2.8 … 0.0") | ★ leave out (the clock keeps the duel time) | show the intermission count (needs its end time from the server) |
| D22 | Gun card faces | ★ the board's light cards | keep the live tier-coloured Frames faces |
| D23 | Low-HP edges (≤ 30 %) | ★ keep (live; the video has none) | drop |
| D24 | The ammo bar when you're not shooting (round 3) | ★ always on while a gun is held (it is the only ammo readout now) | the live fade 2 s after the last shot |
| D25 | The ammo bar's look | ★ one tick per round (the video) on the board's ring; the drawn solid ring = the reload fill | the drawn solid ring as a fraction (no ticks) |
| D26 | Damage-number colours | ★ the video: pink body, cream → yellow headshot, by the latest hit | keep the live white / yellow |
| D27 | The eliminating hit's number | ★ keeps its hit colour (the video) | red (your 11-06 rule) |
| D28 | Running total or stack | ★ one running total, upright (the video) | the 11-07 stack of 3, tilted −8° |
| D29 | Which texts use Luckiest Guy | ★ every TextLabel in the match HUD and the damage numbers (one rule) | the board's texts only |

## 9. Files

| Path | What |
|---|---|
| `source/motion_reference.mp4` | the recording (copied from Downloads) |
| `source/frames/` | overview + scan sheets (1 s) and close-ups (1/30 s) of every moment in §1 |
| `code_map/CODE_MAP.md` | every board part mapped to the live code (read-only) |
| `figma/board_2214-2339.png` | the board's own render (for the pixel check) |
| `preview/gameplayui.js` / `.css` | the engine: `GP.build`, the device layouts, M1–M20, E1–E4, `GP.FX` switches, `GP.GUNS` / `GP.RULES` (live numbers) |
| `preview/demos.js` | tour, compare, health, weapon, roundwon, feeds, scaling + still demos |
| `preview/art/` | the Figma exports (board parts, the Round Won flash set, the WEAPONS thumbnails), `ink/` (the game's splats for the wipe stand-in) |
| `preview/ref/` | your video's frames for the side-by-side (`manifest.js`) |
| `kit/`, `tools/` | the preview kit, recorder, Swift video tools, `render_videos.sh`, `py/cmp.py` (board vs Figma) |
| `videos/` | the videos + posters (round 3); `v3_picks_with_ammo_count/` the picks round; `v2_before_picks/` the first published set; `v1_count_bug/` an unpublished render with the wrong starting count |
| `preview/v2_picks_engine/` | the engine + demos as they were for the picks round (before round 3) |
| `preview/ref/dmg/` | your video 2:31.4–2:32.6, cropped around the damage numbers (the zoomed compare segment) |
| `source/frames/dmg11_*`, `dmgcol/`, `arc_*` | round 3 measurements: damage numbers (colours, pop, life) and the crosshair bar |
| `page/index.html`, `page/stills/` | the plan page and its stills |

**Ports:** 9231 (videos) / 9232 (stills, frames, page checks).
**Board check:** the preview's board still vs Figma's render: mean difference 4.9 / 255 (health 6.3, weapon 9.8: the
board's own pill sits outside the group, so Figma's render leaves it out; the XP feed is drawn at Figma size there).
