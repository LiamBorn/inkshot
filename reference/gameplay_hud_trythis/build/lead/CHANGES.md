# Trythis HUD: lead build record (2026-10-19)

User (Liam): "Look at this plan and add this into Studio. Keep these things: 1. Weapon Selections 2. Ability Selections
3. Healthbar 4. Call-outs. Replace everything else within the Gameplay with the new redesign of the Gameplay to match how
the design of the plan looks. Go ahead in importing this and go with the recommended picks."

- Plan: `../../PLAN.md` (every ★ pick). Contract and ownership: `../CONTRACT.md`.
- Import: `reference/gameplay_hud_trythis_figma_export/README.md` (`Drafts.GameplayHUDTrythisScreen_Import`).
- Parts built by agents: the ink arc `../arc/CHANGES.md`, the round map `../minimap/CHANGES.md`, the strip feed
  `../feed/CHANGES.md`.

## What the user sees

| Part | Before (GameplayHUDNew, 10-16) | Now (Trythis) |
|---|---|---|
| Top bar | jelly roster 6 + 6, Points splats, tilted lime Leading! pill | timer pill, score pills, tug-of-war meter, 10 + 10 team-ink splat cards with rank / HP / kills |
| Leading! | the lime pill at the leader's roster end | the jelly splat outside the leader's score pill, mirrored and in their ink on their side |
| Map | the card | the round 232 px map right on top of the HP bar |
| Ink gauge | the drop + pill | the ink arc (arc agent) |
| Kill feed | pills | strip rows + event rows (feed agent) |
| Key hints | Score TAB · Melee F · Emote B · Menu K | Settings K · Leaderboard TAB · Grenade G · Lobby L |
| Kept as they were | guns (GunSlots), abilities, HP bar (Figma 1042:600 in the old box), call-outs (Countdown / Callout / SpecialPrompt / team call-out), KillBanner, damage arc, enemy-ink border, coin feed, version line | |

F (melee) and B (emote) still work; they just have no hint (D19).

## The template: `StarterGui.UI.Drafts.GameplayHUDScreen_Trythis`

Built by `template_trythis.lua` (21618 bytes, checksum 2947041086) from a clone of the live GameplayHUDScreen:
`built … CanvasGroup=4, Frame=413, ImageButton=10, ImageLabel=236, TextLabel=224 | key bar 1281.7..1883.0 (pad shifts
G 122.5, Settings 314.9) | anchors off 0.5 outside KeyBar: 0`.

- The ScreenGui keeps `Layout = "GameplayHUDNew"`: MatchHud binds GameplayHUDNew, and the call-outs' team tint, the coin
  feed and GameplayScreen's HudNew feed path all test that value. It adds `Design = "Trythis"`,
  `Version = "TrythisV1"`, `FigmaNode`, `TrythisNote`.
- Removed: `Top` (old), `AllyPoints`, `EnemyPoints`, `Leading` (old), `KeyBar` (old rows), `Minimap` (card).
- **Top** (from the import, same place): `TimerPill` holds `ClockIcon`, `Time`, `RollOld` / `RollNew` and `Flash`.
  - The clock's labels draw their outline with RichText `<stroke>` tags (attributes `StrokeBase` / `StrokeAlpha`). A
    UIStroke would still outline a character hidden with `<font transparency="1">`; this was checked in Studio.
  - `AllyScore` / `EnemyScore` (+ `Flash`), `Meter.AllyFill` / `EnemyFill` (+ `Shine`), `Tick`.
  - `Ally.Ally1-10` / `Enemy.Enemy1-10` (rank 1 next to the middle). Each card has:
    - `Splat.RimEdge` / `Rim` / `Body`: InkTint team-ink shading, Rim and Body with a white `Gloss` child;
    - `Splat.Well`: `Glyph` (the Figma head), `Avatar` (headshot, round), `Hit`, `X`;
    - `Track` / `Trail` / `Fill`, `Rank`, `Kills`, and a `Burst` ring.
- **Leading** (as drawn, left) and **LeadingR** (mirrored around the meter's centre x 960.2: mirrored pictures,
  rotation +13, the text reads normally). Splat, Rim and Drop are InkTint with white Gloss children.
- **Minimap**: the import's parts moved up 56.7 px (D8) plus:
  - `MapScreen.MapClip` (a CanvasGroup circle, 224.6 px; MountMinimap fills it), `MapScreen.Ring` (#ebeffa, 3 px),
    and `MapScreen.Reveal.SweepA` / `SweepB` (the intro sweep);
  - attributes `MapStyle = "Round"`, `TouchPosition` (0.0591, 0.34) and `TouchSize` (0.0932, 0.1774).
- **KeyBar**: `SettingsBtn` / `BoardBtn` / `GrenadeBtn` / `LobbyBtn`.
  - Each is a Label (Shadow / Text, the live hint look) plus a Keycap (the live glass cap, 47 × 31, r 5).
  - The labels are FredokaOne 25 px, laid out right to left from the Figma Lobby cap edge (x 1883).
  - `GrenadeBtn.Keycap.LightClip.Light` (the light cap, `KeyDark`) refills from the bottom. Every cap has a `Flash`.
  - Attributes: `Fold` (folds on a gamepad), `PadShift` (design px it slides on a gamepad), `DX`/`DY`/`DW`/`DH`.
- Switches for the agents: `KillFeed` `FeedStyle = "Strip"` and `LeadInset = 0`; `Crosshair` `GaugeStyle = "Arc"`.

### Team-ink pictures (`art/make_inkable.py`, `art/ink/assets.json`)

Each pink piece is split into grey shading (painted with ImageColor3) and a white gloss. Rebuilt in pink, the mean error
is 0.2–1.5 / 255 (card RimEdge 18.8: outline only, mostly covered). `art/check/cards.png` and `art/check/leading.png`
compare Figma, pink, lime and blue.

| Picture | Asset |
|---|---|
| CardRimEdge / CardRim / CardRim gloss / CardBody / CardBody gloss | 96002768066987 / 81786423863785 / 80266929605590 / 101042578897899 / 110091244843299 |
| LeadSplat / gloss · LeadRim / gloss · LeadDrop / gloss | 108581171098270 / 86343939497218 · 72725315986363 / 84974881209463 · 72515343420760 / 82443142829799 |
| mirrored: LeadSplat / gloss · LeadRim / gloss · LeadDrop / gloss | 74413628861277 / 83172988606764 · 135800144815364 / 76626566684909 · 81025169226255 / 97355086329700 |
| mirrored glosses L / B / T | 101782909754205 / 80813909480660 / 134212880961494 (as drawn: the import's 83415243771435 / 72467466117612 / 114644414832341) |

## Code (lead-owned scripts)

| Script | Before (bytes / sum) | After |
|---|---|---|
| `…MatchHud.Screens.GameplayHUDNew` | 82319 / 4193107034 | 85623 / 2892691437 → **86182 / 2203276059** |
| `…MatchHud.Screens.GameplayHUDNew.Trythis` (new) | — | 63488 / 3644256613 → 63711 / 3226168456 → 64835 / 1548523380 → **65058 / 1915614955** |
| `…MatchHud.HudKeycaps` | 21480 / 599523645 | **21929 / 2607741112** |
| `ServerStorage.Tests.Hud.GameplayHUDNew.spec` | 28792 / 515189027 | 48026 / 4034564678 → **48035 / 2097708622** |
| `ServerStorage.Tests.Hud.HudCues.spec` | 33598 / 179110387 | **34456 / 2709068288** |
| HudMotion / Store | 14449 / 3916907438, 19664 / 61361296 | unchanged |

Pushed with `gen_push.py` (`push1`–`push6.json`, `expect` = `before/` or the previous push), each `match, compiles`.

- **GameplayHUDNew**: on a `Design = "Trythis"` template it skips its old roster, Points, Leading! and key rows and makes
  `GameplayHUDNew.Trythis` instead. Its Step runs `trythis` + coins / player / slots / abilities / version.
  - `Refused` also shakes the G hint.
  - `Inspect().Design = "Trythis"` with `.Trythis`.
  - New pure `GameplayHUDNew.grenadeOf(entry)` returns the G slot's item and its cooldown end (the RPG has none).
  - `StepInfo` takes `LobbyText` / `LobbyTone`.
  - With no Design (the parked template) nothing changes.
- **Trythis** (new child module): T1–T9, T4, P1 / P7, H1–H6 as the plan's videos (`preview/src/trythis.js` curves).
  - Cards follow their players and slide between rank slots on a critically damped spring (k 170, c 26).
  - Enemy HP is real for 4 s after a hit. Yours is yellow.
  - Leading! uses the InkSplat Splat land at 1/3 speed, dries over 0.32 s, and breathes (width ± 2.2 % through the aspect
    ratio). The badges are placed from the Top section's on-screen box, so they stay outside the pills on any screen
    shape.
  - It writes `KillFeed.LeadInset` = 52 while the right badge shows.
  - Map: the intro (P1, sweep by two hard-edged UIGradient covers) and the big-map fly (P7). On touch the card holds
    still (MobileController places it).
  - Key hints: held labels read the keys from HudKeycaps.keysFor. G reads `GameplayHUDNew.grenadeOf` +
    SubWeaponConfig.GrenadeCooldown. L reacts to `LobbyTone`. Gamepad text comes from KeyHints (Settings "MENU",
    Grenade "B").
- **HudKeycaps**: caps `KeyBar.SettingsBtn.Keycap` (Settings), `KeyBar.GrenadeBtn.Keycap` (SubWeapon),
  `KeyBar.LobbyBtn.Keycap` (Lobby). Leaderboard reuses `KeyBar.BoardBtn.Keycap`; M is `Minimap.Keycap`.

## Checks

- `smoke_trythis.lua` (detached copy, fake 10 v 10): 20 cards, Leading! sides and the feed's LeadInset 52 / 0, a
  splatted card grey with its X, enemy HP 0.4 then full after 4 s, the clock yellow at 0:57, the G cap 0.1 after 1 s,
  the map's fly, gamepad folds (shifts 120.7 / 310.5 on the spring toward 122.5 / 314.9).
- `preview_live.lua` (drawn in Edit while stepping): `captures/live_t3.jpg`, `live_enemy_lead.jpg`, `live_keys.png`,
  `live_badgeR.png`. The digit roll was checked mid-roll (2:09 → 2:08: only the 8 rolls; 2:10 → 2:09: the whole text).
- `checks/probe_sizes.lua` (11 sizes): nothing off screen. The right badge's box covers the kill feed's top rows as in
  the design (the feed steps down 52 px, D7). The badges' boxes touch the Top box's empty corners.
- Specs `Hud/GameplayHUDNew`: **17 passed, 0 failed** (11 old cases on the plain template + 6 Trythis cases).

## The agents' parts (folded in)

| Part | Switch on the template | Scripts (after, bytes / sum) | Specs |
|---|---|---|---|
| Ink arc (`../arc/CHANGES.md`) | `Crosshair.GaugeStyle = "Arc"` | CrosshairRig 80150 / 2054044846, CrosshairConfig 15610 / 3619421187 | CrosshairRig 43/0, HudPolish 22/0, CrosshairSettings 19/0 |
| Round map (`../minimap/CHANGES.md`) | `Minimap.MapStyle = "Round"` (+ optional `MapTurn = false` north-up, `MapRadius`) | MinimapView 56414 / 2502146151, MapController 71542 / 2380569689 (dot ids) | MinimapRound 17/0, HudPolish 22/0, MapHelpers 19/0, TurfRaster 4/0 |
| Strip feed (`../feed/CHANGES.md`) | `KillFeed.FeedStyle = "Strip"`, `LeadInset` | GameplayScreen 228640 / 2929813250 (+ StripFeed 54850 / 1350334001), MatchHud 130801 / 2282628231, FeedModel 14274 / 3111064726 | StripFeed 15/0, FeedModel 11/0, Hud 442/2 (the 2 = HudCues caps, fixed below), CrossPlatform 92/0 |

None of them needed more on the template than what `template_trythis.lua` already gave it. The round map also needs
the ScreenGui's `ZIndexBehavior = Sibling` (it is): under Global a CanvasGroup draws as a plain Frame.

The feed agent's hooks for lead:
- `hudNewActions` gained `Lobby` / `SubWeapon`.
- GameplayHUDNew's Step info carries `LobbyText` / `LobbyTone`.
- GameplayScreen stands down its KeyBar pose on `Design = "Trythis"` and its map-card poses on `MapStyle = "Round"`.
- `GameplayScreen:OnRefused` feeds the arc's refused shake.

`template_fix1.lua` (1409 / 351684303): the map sweep's second cover sits in `Reveal.LeftHalf` (a left-half clip).
Past half way an unclipped cover re-covered the revealed right half, which showed in the Edit preview. Trythis
65058 / 1915614955 and spec 48035 / 2097708622 follow it (push5).

The HudCues spec (`HudKeycaps (pure)`) knew 16 caps. It now knows 19 and checks the Trythis caps on the Trythis template:
34456 / 2709068288 (push6), `Hud/HudCues` 18/0.

## Live (swap)

`swap.lua` (2055 / 4212252472, gen_swap) ran in Edit:
- `UI.GameplayHUDScreen` (Version GameplayHUDNewV1) → `Drafts.GameplayHUDScreen_HUDNew`;
- `Drafts.GameplayHUDScreen_Trythis` → `UI.GameplayHUDScreen` (Design Trythis, Layout GameplayHUDNew, Enabled false
  as before).

**Rollback** is `rollback.lua` (2057 / 1216752600): the reverse swap, no code revert. The parked template has no
Design / MapStyle / FeedStyle / GaugeStyle, so every new path stands down. Per part, without a swap:
- remove `Crosshair.GaugeStyle` (the pill gauge), or set the module attribute `GaugeStyle = "Pill"` on CrosshairRig;
- remove `Minimap.MapStyle` (the old card code; the round card art stays), or set `MapTurn = false` for north-up;
- remove `KillFeed.FeedStyle` (today's pills).

## Suites with the Trythis template live

- `Hud/`: **461 passed, 0 failed, 3 skipped**.
- `CrossPlatform/`: **92 passed, 0 failed, 1 skipped**. TouchLayout clones the live template and steps GameplayScreen +
  GameplayHUDNew on touch.

## Playtest (Studio, 2026-10-19)

- Run 1 (TDM on TestingMap): the client's screen binding hit "Script timeout: exhausted allowed execution time" while
  the server built the TestingMap nav graph (2.6 s). The loading screen logged "Lobby timed out". It got through
  GameplayHUDScreen and stopped at LobbyScreen, so the lobby never started.
  - Measured in Edit afterwards, binding one screen (clone + UiScale + BigText + UiFx) takes: Trythis 174 ms,
    the old HUDNew 80 ms, LobbyScreen 25 ms. Nowhere near a timeout: a starved boot, not the template.
- Run 2 (CTF on TidewaterPlaza): `[UiScreens] bound 21 designer screen(s) from UITemplates in 10.3 s`, `lobby ready`.
  - On the real client, MatchHud bound GameplayHUDNew on the Trythis template: Inspect `GameplayNew.Design = Trythis`
    with 20 cards, 4 hints and the round map. The Crosshair got 10 arc parts, `MapClip` got the minimap mount, and
    `KillFeed` got the strip rows.
  - No errors or warnings from GameplayHUDNew, Trythis, StripFeed, MinimapView or CrosshairRig.
- **Then Studio stopped drawing** (window in the background: ViewportSize 1 × 1, 0 RenderStepped frames). The loading
  screen and MatchHud.Step run on RenderStepped, so the HUD could not be seen stepping in a match.
  - Play was stopped and the playtest lock released.
  - **An on-screen match check is still owed.** Watch for: the intro, cards in a real round, a splat in the strip feed,
    G cooldown, M open/close, the CTF flags on the round map, frame time with MapTurn on / off.

## Not done

- **P5** (fresh ink flashes white on the map) is not built. It needs TurfRaster to mark newly claimed pixels; no owner.
- The on-screen match playtest (above) and a phone frame-time check of the round map.
- The Figma key bar's spelling "Leaderbord" is "Leaderboard" in game (D20). The frame's S for Settings is K (D22).

