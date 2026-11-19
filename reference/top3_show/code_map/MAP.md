# Top 3 show — code map (2026-10-21)

Read-only map for the plan that replaces part 3 of today's round-end show (the Top5PlayersScreen line-up) with the
Figma "Top 3" (3 players on a per-map spot, animations, orange goo plates: "1st / 2nd / 3rd + name", "N Splatters",
"N Lifetime", `Using "<weapon>"` in its rarity colour). Studio was NOT connected: every claim comes from the saved copies
under `reference/` (newest copy of each script, see "Files used"). Line numbers are those copies' lines. Checksums are
`(h*31+byte) mod 2^32` computed on the copies here.

**Aliases** (all under `reference/`; WR = `weapons_redesign/code/mirror/` 10-13, DF = `deathscreen_final/code_map/live/`
10-21, LC = `lobby_camera/code/new/` 10-18; `…MatchHud.` = `StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.`)

| Alias | File | Note |
|---|---|---|
| ME | WR `…MatchHud.MatchEndShow.lua` | 2277088797 = match_end/CHANGES.md:82 (unchanged since the 10-09 build) |
| T5 | WR `…MatchHud.Screens.Top5PlayersScreen.lua` | 951645027 = CHANGES:72 |
| RE / RT | WR `…MatchHud.RoundEnd.lua` / `…Models.ResultsTimeline.lua` | 1401464898 / 1309240916 = CHANGES:34/33 |
| MEC | WR `ReplicatedStorage.Shared.Config.MatchEndConfig.lua` | 2179970265 = CHANGES:127 (post splat wipe) |
| LU / MVPS / JMS | WR `…Models.Lineup` / `…Screens.MvpWinnerScreen` / `…Screens.JudgingMeterScreen` | 4115809495 / 185913078 / 2315566671 = CHANGES |
| MS / AC / TM | WR `Shared.Modes.MatchScore` / `Shared.Modes.Accolades` / `Shared.Types.Match` | 2553079804 / 389111515 / 3981924921 = CHANGES |
| MM / HUD / UIC / PV | DF `MatchMachine.lua` / `MatchHud.lua` / `UIController.lua` / `Preview.lua` | 10-21 live pulls (3606091354 / 2282628231 / 383128895 / 684465220) |
| CVC / KP / PA / CC | LC `…Controllers.CharacterVisualController.lua` / `Shared.Characters.KidPoser` / `…PuppetAnimator` / `…CameraController` | 10-18 (CVC 2108529781) |
| PS | `settings_inkshot/build/rebind/after/ProfileSchema.lua` | schema v12, 298384617 = its CHANGES:87 |
| DS / KEYS / ROT / MC | `matchmaking/build/srv/pull/DataService.lua`, `matchmaking/build/banner/pull/Keys.lua`, `…/srv/pull/RotationConfig.lua`, `…/srv/pull/MatchConfig.lua` | 10-20 |
| IR / IC | `loadout_select/build/rarity/after/ItemRarity.lua` / `ItemCatalog.lua` | 10-17 (3791178021 / 229821537) |
| EC / EP | `gameplay_new_live/emote/after/…EmoteConfig.lua` / `…EmotePoser.lua` | 10-14 (EC 2628413683 = its CHANGES) |

---

## A. Today's end-of-match show

### A1. Phases and the clock
- Match phases: Playing → FinalPhase → **Ended 2.6 s** (TIME'S UP! / FINISH!) → **Results 20.35 s** → Resetting 1 s
  (MC 80-94; `MATCH_END_SHOW = 20.35` = the three part lengths). Results controls are locked, combat is off (MatchPhases WR 24-33).
- Rotation (lobby servers): Round → Results (**ResultsDuration 20.35**) → Voting (**VoteDuration 10**) → Loading (ROT 82-88);
  MatchService's own Results phase lasts ResultsDuration + VoteDuration while the rotation runs (DF RotationMachine 25-34, 364).
- Server order at round end: `_finishRows` builds the Showcase (MM 1852) → phase Results (1857) → `FireAll("MatchResults")`
  (1859) → `MatchEnded` handlers (1860-1866: ProgressionService rewards). Late joiners during Results get the results too
  (`SendSnapshot`, MM 3249-3263).
- Client clock T = seconds since this client has this round's results AND the Results phase: the rotation's phase
  "Results" when a rotation state exists, else MatchPhase "Results" (HUD `layers` 2066-2082; RE `_stepResults` 728-760).
- The show plays only with `MatchEndConfig.Enabled` and `results.Showcase`; else the old judge + results board (RE 398-405).

### A2. Timeline (splat wipe, all three parts present)
Computed from `RT.showSchedule` (RT 404-426): Cover = `SplatWipe.coverTime()` 1.2 (0.3 plan s at InkSplat 1/4 speed,
`matchmaking/build/banner/pull/SplatWipe.lua` 100, 135-137) + 0.05 (RT 393), Hold 0.15 (MEC 58), reveal 0.95 (RE 373-374),
part lengths Mvp 6.2 / Judge 6.5 / Lineup 7.65 (MEC 64-66).

| T (s) | Beat | Source |
|---|---|---|
| −2.6 | Ended: callout stamp on JudgingScreen (shows until the first cover) | RE 235-266, 667-675 |
| 0 → 1.25 | wipe 1 covers (viewer's ink); every screen Prepared, `show:SetMap(nil)`, `PrepareMvp` | RE 461-517, 570-618 |
| 1.25 / 1.40 | `Enter("Mvp")` under the cover / reveal (m = T − 1.40) | RE 541-567; RT 448-464 |
| 2.35 / 2.40 | MVP puppet Victory → gun-ready (VictoryTime 0.95) / banner + cue MvpReveal (BannerAt 1.0); name 2.5, score count 2.75-3.35 | ME 965, 171; MEC 70-76; RT 487-489 |
| 6.20 → 7.45 → 7.60 | wipe 2 → `Enter("Judge")` (live world, Overview camera) → bars (j = T − 7.6) | ME 1247-1260 |
| 8.40 / ≈11.05 | JudgeDrumroll (j 0.8) / JudgeReveal at j = 0.8 + drum sample length − 0.05 (3.45 with a 2.7 s sample) | RT 90-101, 490-494 |
| 12.70 → 13.95 | wipe 3 → `Enter("Lineup", { CardPoints = top5:GetCardPoints(), Viewport })` | RE 545-557 |
| 14.10 | line-up reveal (l = T − 14.1); jingle Victory / Defeat / DrawJingle for players with a row | RT 495-500 |
| 14.70 → 15.10 | cards pop #5 first … #1 last (CardsAt 0.6, stagger 0.1, pop 0.3), cue LineupPop per card | MEC 84-90; RT 501-511 |
| 15.30 / 16.20 | LOBBY + XP strip (ButtonsAt 1.2), XpTick over 0.9 s / LevelUp | RT 512-522; T5 787-818 |
| 20.35 | rotation Voting → `Results = showResults and not showVote` false → interrupt → `show:Leave()` | HUD 2077, 2590; RE 846-865 |

- Skipped parts close the gap: no MVP (`Showcase.Mvp` nil = nobody scored > 0) → judge from T 0; no two teams
  (FFA, Gun Game: `JudgeModel.fromResults` < 2 teams → nil, WR JudgeModel 477-479) → MVP then line-up. The last part holds to
  the vote (Finish = math.huge) (RT 361-364, 416-424; RE 410-414). The goo-wipe table in match_end/CHANGES.md 13-23 is the
  pre-splat version (17.5 s); the splat change is CHANGES 118-136.

### A3. The 3D stage (MatchEndShow)
- Built by MatchHud: `MatchEndShow.new({ Visuals = CharacterVisualController, Camera = CameraController, LowQuality })`,
  LowQuality = SavedQualityLevel ≤ 3 (HUD 571-584; UIC 185). The map is `Workspace.ActiveMap` (ME 314-325).
- **Stage spots**: optional `map.Showcase.MvpSpot / MvpCamera / LineupSpot / LineupCamera` (BasePart or Attachment; camera
  markers may carry `FieldOfView` 1-120) (ME 35-39, 327-345). **No map has them** (match_end/CHANGES.md 87-90). Fallback =
  the MVP's / rank 1's **team spawn pad** top, facing the map centre (`MapQuery.getSpawnPads/getPadTop/getBounds`), camera
  turned through `Headings` {0, ±20, ±40, ±60, ±90, ±120, ±150, 180} to the first clear view (ME 182, 467-490, 879-920, 1047-1079).
  Feet are snapped by a ray from 3 above to 5 below, `Include = {map}` (ME 347-371).
- **Display puppets**: `CVC:CreateDisplayPuppet({ CFrame = Park, CombatantId, WeaponId = entry.WeaponId, Skin = entry.Skin,
  Color = team ink, Emote = "None" })` (ME 519-543). They wear the combatant's own avatar (clone of
  `ReplicatedStorage.Avatars.<Id>`, Default while it loads, Mannequin fallback) (CVC 18-23, 1852-1853), hold the given gun model
  + skin (else the record's equipped one) (CVC 1869-1873), wear the ink backpack (1874-1875), never get an outline (1861).
  They wait parked at (0, 6000, 0) + 12·n (ME 181, 496-510). MVP built at `Enter("Mvp")` (ME 1221-1226); line-up built
  hidden one per Step (not during the MVP reveal + push + 0.3 s), the rest at `Enter("Lineup")`; the MVP's puppet is reused
  as rank 1 when id, gun and skin match (ME 1180-1202, 1322-1331).
- **Poses**: MVP Victory until part time 0.95, then "None" = gun-ready (ME 952-967); line-up rank 1 Victory the whole part,
  ranks 2-5 "None" with ±1.5° yaw sway at 0.22 Hz; turn-in {0, 12, 12, 20, 20}° (ME 1136-1155, 174-175; MEC 106-108).
- **Camera**: `SetMode("Scripted", true)` (a cut) for Mvp and Lineup, pose re-applied by `BindToRenderStep("InkwaveMatchEndShow",
  Camera + 2)` (ME 615-669). Judge: `SetMode("Overview")`, a crane to MapBounds' bottom centre + (0, 248, −72), looking at
  +(0, 0, 12), Omega 1.9 (ME 1259; CC 580-594; DF CameraConfig 226-230). MVP: FOV 40, framed into `Mvp.Area`
  {X0 .04, X1 .40, Y0 .12, Y1 1} by `Lineup.fitMvp`, push 1.15× → 1 over 1 s, drift 0.3 studs/s (MEC 77-80, 95-98; ME 939-950).
  Line-up: FOV 50 (or the marker's), fallback camera 16 studs from rank 1's feet and 6.5 up, pull-back from 0.6× over 0.6 s,
  then still (MEC 100-102; ME 172-173, 1125-1134).
- **Line-up placement**: each player stands on the ray through his card point (T5:GetCardPoints in GUI px + the GUI origin from a
  `MatchEndGuiProbe` ScreenGui) from the final camera, dropped onto the floor along that ray, so feet sit on the cards
  (ME 787-833, 978-1123; LU 160-205; `Lineup.defaultCards` = the Top5 design points when the screen gives none, LU 249).
- **Depth of field** (MVP only): own `MatchEndDepthOfField` (InFocusRadius 8, FarIntensity 0.7); other enabled DOFs switched
  off and restored; none on low quality (ME 730-785; MEC 99).
- **Live world hidden**: `CVC:SetLiveHidden(true)` in Mvp / Lineup (every live puppet, the local one too, culled while its
  animator keeps running; `GetAttachment` nil, so name tags / enemy bars / FX anchors leave them), false in Judge
  (ME 703-717, 1238, 1258, 1290; CVC 66-71, 1783-1792).
- `Leave()`: camera mode / pose / FOV back (a death cam's Spectate comes back as Follow), live puppets back, lighting exact,
  every puppet destroyed, probe removed; safe twice (ME 671-701, 1342-1371).

### A4. What the Top5PlayersScreen binder does
- Template `StarterGui.UI.Top5PlayersScreen`: `Screen.Place1..5` { `Award` {Title, Reason}, `PlayerName`, `Rank`,
  `Stats.Panel.{Score,Kills,Assists,Deaths}Row.Value`, `YouTag` }, `Screen.LobbyBtn`, `Screen.XpStrip` {`LevelUp`}; texts are
  Frame {Shadow, Text} (T5 7-15). Place1 centre and lowest (960, 892 @1080p), **Place2 left (681), Place3 right (1239)**,
  4 / 5 outside (top5players_export/README.md table; PLAN D10).
- `Prepare`: name (NameOf → DisplayName → "Player"), "1st".."5th", Score / Kills / Assists / Deaths, awards via
  `Accolades.describe`, a seeded slot-machine roll, YOU = name in own ink (lerp 0.3 to white) + YouTag; unused places
  hidden (T5 622-694).
- `Render(l)`: pops, stat count-up (0.5 s), award roll 0.3 s then a cut every 2 s, LOBBY + XP strip at ButtonsAt, "+N XP
  +N COINS" count, LEVEL UP! (T5 191-289, 759-822; MEC 37-42, 84-90). Enabled at alpha 0 for the whole show so its layout
  exists for the card points (RE 666, 696-712).
- **LOBBY** = the only skip (D7): `onLobby` → `MatchHud._lobby` (dismiss these results, then `OnLobby` → UIController
  `MainMenuRequested`) (T5 538-553; HUD 1051-1059, 1531-1539; UIC 168-170); gamepad selects it at l ≥ 1.25 (RE 715-723);
  `GetResultsButtons` returns it during the show (HUD 2912-2921). The XP strip is the only match-end XP / coins readout
  (board retired, D3); data from `ResultsScreen:GetXp()` (RewardGranted) (RE 701-708).

### A5. Switches / rollbacks
- `MatchEndConfig.Enabled = false` → old judge + board (put ResultsDuration / Results back to 12 / 17.1) (MEC 18-19;
  CHANGES 25-26, 114-116). `Wipe` "Splat" | "Goo" | "Cut" (MEC 22-24; RE 378-395).
- `MatchEndConfig.Board` is declared (MEC 20-21) but **no script in the copies reads it** (grep): not a working switch.
- A part without its screen / data is skipped; a failing part warns once and the rest plays (RE 363-371). Template screens
  can go back to Drafts + Keys / ScreenPolicy / specs from `match_end/code/lead/before/` (CHANGES 114-116).

### A6. Replace vs keep (facts for the plan)
- **Replace (part 3)**: Top5PlayersScreen + binder; ME's line-up half (`PrepareLineup`, `enterLineup`, `lineupShot`,
  `stepLineup`, LineupSpot / LineupCamera, card-point placement); RT line-up cues (LineupPop per card, jingle at its reveal,
  XpTick / LevelUp at ButtonsAt); MEC `TopCount` 5 (also the Showcase size), `Top5`, `Lineup`, `Stage.LineupFov / PullBack*`.
- **Keep**: MVP part (MVPWinnerScreen, ME Mvp half), bars (JudgingMeterScreen, Overview), the wipes, RoundEnd / RT machinery,
  Showcase + MatchScore. Rank 1 of the Top 3 is the MVP just shown in part 1 (same `Showcase.Top[1]`, RE 473).
- **Must be re-homed if Top5 goes**: LOBBY (skip + gamepad default, `GetResultsButtons`), the XP / coins strip, YOU marking.
- **Owner pick to flag**: today #2 stands LEFT and #3 RIGHT (D10, match_end/PLAN.md 560-577); the Figma frame
  (`top3_show/figma/top3_frame.png`) puts **2nd right, 3rd left**.

---

## B. Data: `MatchResults.Showcase`
- Built server-side in `MatchMachine._buildShowcase` from `_finishRows` (pcall'd; a failure only drops the show)
  (MM 1959-1968, 2058-2212). Types in TM 127-175. Sent inside the `MatchResults` s2c remote (DF Remotes.lua 119;
  `FireAll`, MM 1859); the client keeps the whole payload as `store.Results` after a shape check (WR `…MatchHud.Bindings`
  78-83, 193-195); RoundEnd reads `results.Showcase` (RE 402).
- `Showcase = { Version = 1, Mvp: CombatantId?, Top: { ShowcaseEntry } (ranks 1..min(TopCount 5, eligible)), Teams:
  { {TeamId, Kills, Assists, Deaths, Captures} } (empty in FFA) }` (MM 1975, 2206-2211; TM 148-161).
- **ShowcaseEntry** (MM 2122-2141; TM 127-146): CombatantId, TeamId, Rank, Score (match score), **Kills (this match)**,
  Deaths, Assists, Captures, Returns, Headshots, Dominations, BestStreak, **WeaponId**, **Skin**, Awards, AwardValues,
  DisplayName, AvatarUserId.
- **Score** = 100·K + 50·A + 300·flags captured − 25·D, whole, floor 0 (MEC 27-33; MS 86-94). Ties: higher score, more kills,
  fewer deaths, more assists, more captures, lower CombatantId (MS 109-131). MVP = rank 1 when score > 0 (MS 152-158).
- **Who is ranked**: every results row without `Left = true`, both teams, **bots included** (MM 2076-2089; MS 137-149).
  Leavers keep a Left row but are not ranked; QUIT MATCH quitters and rotation-swapped bots have no row (MM 1885-1890,
  1924-1958). Team and FFA modes use the same ranking; Teams totals only when `TeamType == "Teams"` (MM 2144-2184).
- **Weapon**: `mainWeaponOf(match.WeaponKills[id])` = the gun (WeaponConfig weapon) with the most splats, guns before subs
  (grenade), ties by slot order then id; specials never (MM 2000-2035). No splats → the loadout snapshot taken at join
  (`match.Loadouts[id].WeaponId`, MM 2102-2107, 2920-2925). It is NOT "the held gun at the end". A grenade-only player gets
  `InkGrenade`. **Skin** = the record's slot skin attribute for that weapon, nil = default (MM 2037-2056).
- **Per-weapon kills in a match**: yes — `match.WeaponKills[killer][itemId]` (weapon, bomb sub, and since 10-13 the
  SpecialId) (MM 2787-2828); copied onto rows that splatted as `row.WeaponKills` (MM 1917-1922; TM 110-112).
- Medals: the "MVP" medal is moved to `Showcase.Mvp`'s row and off all others (MM 2186-2204).

## C. Lifetime splats
- Profile (schema **v12**, PS 3; Migrations CurrentVersion 12, settings_inkshot CHANGES 88): `Stats { Matches, Wins, Kills,
  Deaths, TurfInked }` (PS 9, 183, 228, 332-333) — **`profile.Stats.Kills` = lifetime splats**; also
  `WeaponKills { [itemId]: count }` = all-time splats per weapon / sub (v5; PS 25, 197).
- Incremented in `ProgressionService/Progression._grant` (WR 231-238: `stats.Kills += reward.Stats.Kills`; WeaponKills
  241-255), run from `MatchService.MatchEnded` (WR ProgressionService 9-17) — i.e. **after** the Showcase was built and sent
  (MM 1852 vs 1860-1866). Per match capped at 200 kills (WR ProgressionConfig 105-107; Rewards 122). Nothing is granted
  for Custom / Test sources or NoRewards matches (ProgressionService 11-15); bots are skipped (Progression 7).
- Who can see it: only the owner (`PlayerDataSync` view, PS 1716; Bindings 199-200). **Not** replicated to other clients
  (no leaderstats anywhere in the copies). Precedent: DataService mirrors `Stats.Wins` into the Player attribute `Wins` on
  every profile sync (DS 26, 106-117; KEYS 105-107); a profile change triggers that sync (`OnChanged = scheduleSync`, DS 243-248).
- Bots: no profile and no stats (bot names / avatars only, WR `Server.Bots.BotIdentity` 4-15).
- What adding it would take (no schema bump needed): either mirror `Stats.Kills` as a new Player attribute next to `Wins`
  (+ a Keys.PlayerAttributes entry), or add a field to ShowcaseEntry from the server (MatchMachine has no DataService today:
  it would go through its MatchEnvironment), remembering the pre-/post-grant timing above. Bots need a rule (hide or fake).

## D. Rarity and names
- `Shared.Config.ItemRarity` (IR 16-31): `Order` {Common, Uncommon, Rare, Epic, Legendary}; `of(id)` (item Rarity field →
  arsenal price tier → Common; a skin id → the skin's Rarity) (IR 104-132); `Tiers[id]` for arsenal weapons + specials
  (135-141); `PriceTiers` free / <2000 / <3000 / <3500 / else Legendary (45-50); `rank(tier)` 1..5.
- Colours (IR 62-85): **Gradient** (name, UIGradient Rotation 0, stops 0 / .5 / 1): Common FFFFFF-9C9C9C-E0E0E0, Uncommon
  70FF91-00BC2C-70FF91, Rare 6EFFF3-0095FF-6EFFF3, Epic FF00EE-9900FF-FF00EE, Legendary FFEA00-FF8000-FFEA00. `BarGradient`
  = same but Common ends white. **Color** (one ink): Common (222,226,234), Uncommon (62,232,102), Rare (44,170,255),
  Epic (196,40,255), Legendary (255,176,0). The HUD uses `GameplayHUDNew.tierOf` → ItemRarity (DF GameplayHUDNew 214-235, 2019-2049).
- `ItemCatalog RARITY` (IC 160-170): InkAK Common, InkBurstRifle Uncommon, InkShotgun Rare, InkSniper Epic, InkPistol
  Common, InkGrenade Common, InkRPG Legendary, TidalSlam Rare, InkTempest Epic. Hidden legacy weapons SwellRoller,
  TidebucketSlosher, GyreSplatling have no Arsenal / RARITY → Common (IC 210-214). Arsenal prices IC 147-155.
- Skins: own `Rarity` field (IC 185-205); colours in `Shared.Config.Rarity` (5 tiers, stars 1-5: Common (180,186,196),
  Uncommon (112,214,120), Rare (90,160,255), Epic (184,110,255), Legendary (232,96,104)) (loadout_select/build/pull/Rarity.lua
  27-35). Crates add **Mythic** as a 6th tier with no skins yet (WR CrateConfig 6-11, 26, 52).
- Display names: `ItemCatalog.Items[id].DisplayName` ("Ink AK", "Ink Pistol", "Ink Burst Rifle", "Ink Shotgun", "Ink
  Sniper", "Ink RPG", "Ink Grenade"…) (IC 326-339); same names in `WeaponConfig.Weapons[id].DisplayName` (WR 200, 255, 388,
  453, 514, 572); the HUD's `UIController.Catalog.weapon(id).Name` (DF Catalog.lua 177-203). Skin names:
  `ItemCatalog.Skins[skinId].DisplayName` ("Koi", crate skin names) (IC 185-205).

## E. Maps
- `RotationConfig.Maps` (ROT 73-76): **TidewaterPlaza** {TDM, CTF}; **TestingMap** {TDM, CTF}, MinTeamSize 10. Modes TDM /
  CTF 600 s (ROT 77-81). Boot / lobby map TidewaterPlaza; specs build `SpecArena` (remove_test_arena/CHANGES.md 9, 39-56).
  TestingMap fails MapCheck (23 errors, matchmaking/build/CHANGES.md 28).
- Matchmaking maps (10-20): `ServerStorage.Maps.Starter1v1..4v4`, SupportedModes "Duel", IsTestMap false, baseplate
  arenas 96×128 … 160×224 studs, pad on a 4-up deck against the end wall, no TeamForcefields / Objectives / Decor, MapCheck
  strict 0 errors / 0 warnings (matchmaking/build/maps/CHANGES.md 6-20, 47-58); display names added to Catalog MAPS (DF Catalog 116-124).
- Model structure (new_map/PLAN.md 75-87): `ServerStorage.Maps.<MapId>` with attributes DisplayName, SupportedModes,
  MaxPlayers, IsTestMap; folders Geometry, Spawns (pads tagged SpawnPoint, TeamId), Volumes (KillVolume + one MapBounds),
  optional Objectives / BotNodes / Decor; feature folder TeamForcefields (WR MapConventions 22-36).
- **A top-level `Showcase` folder is not a known folder**: MapValidator reports `Structure.UnknownChild` (Warning) for it
  (WR MapValidator.StructureRules 48-57) — strict MapCheck maps (Starter*) would stop being 0-warning unless MapConventions
  learns the name. Marker BaseParts inside the map are also hit by ME's floor / sight rays (Include = map, ME 347-359).
- Hard-coded MapId lists (new_map/PLAN.md 167-177): RotationConfig.Maps, UIController.Catalog MAPS, Menus.Screens.Room
  MAPS, Tests.Maps["TidewaterPlaza.spec"] list (+ StarterArenas.spec), MatchConfig LobbyMapId / AutoRotation, QueueConfig.
- No per-map camera / overview / stage data exists: nothing per map beyond the model (new_map/PLAN.md 22-23); the show only
  knows the optional Showcase markers + the spawn-pad fallback; the bars' Overview is computed from MapBounds (CC 580-594).
- Runtime lookup: maps are cloned into `Workspace.ActiveMap` at their authored position, streaming Persistent
  (WR MapService.MapManager 5-6, 205-225); server `MapService:GetActiveMap()` (WR MapService 96-97); client
  `Workspace:FindFirstChild(Keys.Instances.ActiveMap)` (ME 322); `results.MapId` / ReplicatedStorage `MapId` give the id.
  The round's map stays loaded through Results (the lobby map returns at Resetting, MM 2214-2224).

## F. Animations and the character rig
- Rig: the gameplay character is an invisible collider; the visible "puppet" is a pooled rig whose kid form is the
  combatant's own **R15** Roblox avatar, animated **procedurally** by `PuppetAnimator` + `KidPoser`, retargeted by `AvatarRig`
  (CVC 3-6, 15-23; WR AvatarRig 5, 81; TemplateBuilder 472 R15). Avatar templates are stripped of `Animator`,
  `AnimationController` and every animation package: **"never animated by Roblox animations"** (WR AvatarService.TemplateBuilder
  43-64, 101-115). So no AnimationTrack / animation asset ids exist; an imported Roblox animation would need new plumbing.
- Pose kinds (`KidPoser.EmoteKind`, KP 40): None, **Victory** (looping hop + wave), **Defeat** (slump + sway) (KP 421-456;
  WR CharacterVisualConfig 307-312), and the 6 match emotes **Wave 2.4 s, Cheer 2.2, Dance 4.8, Point 1.8, Laugh 2.6,
  Salute 2.2** (EC 19, 46-53; poses in EP; KP 457-459). The 6 ease in / out and end after their Duration (EC 193-200;
  EP 153-164); Victory / Defeat loop forever. `PuppetAnimator:SetEmote` restarts the clock only when the kind changes (PA 728-733).
- Display puppet API (CVC 133-170, 1832-1969): `SetCFrame`, `SetEmote(kind)`, `PlayAction(action, data)` (Fire, Aim*,
  Throw*, Flinch, Dodge, Roll, Flick, Spin, SpecialLeap / Slam, **Inspect** {Elapsed}, InspectEnd, Slide, Melee; PA 68-85),
  `SetAim`, `SetWeapon(id, skin)`, `SetWeaponOffset`, `SetState(KidGround | KidAir)` (jumps), `SetForm(Kid | Squid)`,
  `SetColor`, `GetAttachment`, `Destroy`. `DisplayOptions.Unarmed` = empty hands, arms swing (lobby walkers; a later
  `SetWeapon` re-arms) (CVC 146-148, 1864-1868, 1920-1925).
- Match emotes in play: B wheel → `RequestEmote {Index}` → EmoteService → Player attributes `Emote` / `EmoteAt` → every
  client calls `CVC:SetEmote(combatantId, name)`; starts only in Intro / Playing / FinalPhase ("the round-end show and the
  lobby have their own poses"); bots never emote (EC 57-64; gameplay_new_live/emote/CHANGES.md).
- Persistent characters: every character model is ModelStreamingMode Persistent (WR CharacterService 24-25, 185).

## G. Match servers vs rotation rounds
- Lobby servers (rotation): the show runs 0 → 20.35, then the vote (10 s) takes over; every human goes to the lobby at the
  reset (A1). Only lobby servers have a lobby for the Top5 LOBBY button to go to.
- Matchmade servers (`Deployment.Mode = "LobbyAndMatch"`, same place; Duels 1v1-4v4 vs bots, arcade CTF / TDM / FFA ≤ 4
  humans with join-in-progress) (matchmaking/build/CHANGES.md 3-5, 40-46): no rotation runs, so the client has no rotation
  state and MatchPhase "Results" drives the show (HUD 2071); Results = MatchConfig's **20.35 s**, no vote.
- Trip back: the server teleports at **Resetting + ReturnDelay 1 s** ("after the whole round-end show") (DF
  MatchPlaceReceiver 20-21, 76, 401-414; srv/CHANGES.md 105-107). The client shows RETURNING TO LOBBY under a lime wipe
  **1.6 s before Results end** (`ReturnLead`), i.e. at T ≈ 18.75 (DF MatchTripController 16-20, 59, 662-669, 695-701).
  So on match servers the show must read by ~T 18.7; on lobby servers by T 20.35.
- LOBBY on a match server: LobbyFlow is disabled there (DF LobbyController 198-201), so the button only dismisses the show.
- Duel = one life per round, ROUND n banners within one match, bars unit "ROUNDS"; FFA has no bars (maps/CHANGES.md 58;
  DF MatchTripController 12-15; MEC 45-51).

## H. Tests, counts and preview recipes
- Specs pinning the show (WR `ServerStorage.Tests.MatchEnd.*`, `t.it` counts): ShowTimeline 12 (schedule, gaps, cues incl.
  "a pop per card, best last" 164), RoundEndShow 7 (one clock, cues, skips, interrupt; newest copy remove_test_arena/delete/
  after, 293-409), JudgeSuspense 6, MatchScore 14, Accolades 14, **MatchEndShowcase 5** ("builds the top 5" 203; Results =
  20.35 = Timeline sum 404), JudgingMeterScreen 14, MvpWinnerScreen 14, **Top5PlayersScreen 21** (145-533: parts, pops,
  roll / cycle, YOU, card points, LOBBY inert until ButtonsAt, XP strip, 4K fit), **Lineup 12**, **MatchEndShow 17** (231-557:
  MVP camera / DOF / Victory, Overview, one build per Step, "stands every player right above their card", markers before
  the pad, exact restore), LiveHidden 4. Other pins: Tests.Match.SharedModes / MatchContext (20.35), AudioFX.CueMapping
  USED_CUES (MvpReveal, LineupPop) (match_end/CHANGES.md 111, 130-133), Hud.DeathFlow late-bind order lists the three
  show screens (DF DeathFlow.spec 612-614, 787-789).
- **Registered screens = 24** since 2026-10-20 (MatchmakingScreen added; KEYS 253-290): `Tests.UIKit.UiScreens.spec`
  `toBe(24)` (matchmaking/build/banner/code/specs/UiScreens.spec.lua 2, 32, 40), `Contracts.spec` 260 `toBe(24)`,
  `UiTemplatesLive.spec` `>= 21` (banner/pull 62). Show screens: ScreenPolicy Results layer 47, Orders 3-5 (DisplayOrder
  50-52), Transition None (DF ScreenPolicy 23-24, 77, 113-115).
- Previews (Studio, Client): `UIController.DevBridge:Invoke("Scene", { Name = "Results", Scores = {a, b} })` fakes 8v8 TDM
  results WITH a Showcase (top 5 by MatchScore, `SHOW_WEAPONS` InkAK / InkSniper / InkShotgun / InkBurstRifle / InkRPG, no
  skins) + RewardGranted 340 XP / 60 coins + rotation "Results" (PV 13-15, 234-298, 473-476, 504-510);
  `{ Name = "Ending", Kind = "Finish", ResultsAfter = 2.6 }` plays callout → Results (PV 16-17, 478-502). Also "Freeze",
  "Inspect" (→ `MatchEnd { Mvp, Meter, Top5, Stage }` + the RoundEnd log), "Device", "EndPreview" (UIC 329-376; HUD
  2989-2996); CVC DevCommand "LiveHidden" (CVC 1511). Edit-mode screen previews: match_end/code/lead/preview/preview_d.lua
  (`(kind "top5", t, {Box, Xp, LocalId, Count})`), preview_b.lua, code/C/preview/. The 3D stage needs a playtest
  (CreateDisplayPuppet errors before CVC Start; CHANGES 165-171). Playtest: Deploy (`LobbyController.DevBridge "Action"
  "Deploy"`) then admin `\time 10` / `\endround` (match_end/PLAN.md 536-558).

## I. Other relevant facts
- No crate / case drop at match end: the only `CrateService:Give` callers are the admin `crate` command and CrateService's
  Studio DevBridge "Give" (WR AdminService.Commands.crate; inventory/build/S/after CrateService 8, 171-172, 331-336;
  ConsumableService:Give gives consumables, not crates); players open crates from the inventory, in the lobby only
  (skin_crates/PLAN.md 39 D1; WR CrateConfig 6-11). A match-end drop would be new.
- Match-end rewards: XP and coins (`RewardGranted`, Progression), MVP medal → PerMedal 20 coins (WR ProgressionConfig 81),
  Kill / assist / headshot coins (Rewards). Shown only by the Top5 XP strip during the show.
- Award titles (Accolades.List: MVP, Mercenary, Team Player, Flag Runner / Guardian, Headhunter, Unstoppable, Dominator,
  Survivor, Sharpshooter, Demolisher, Close Quarters, Top 5) are only used by the Top5 cards (AC 67-96).
- Tester audit (10-18): MATCH-12 live checks still owed (CTF FLAGS, draw, < 5 players, phone / pad LOBBY, GUI inset);
  MATCH-17 non-top-5 players get no personal result; MATCH-18 lobby menus close for everyone at Results
  (tester_build/audit/DIGEST.md 638-639, 658-665).
- Gotchas from the records: Rojo / InkSync may overwrite Studio edits (keep local copies + checksums); shared Studio
  sessions (checksum before every push); UiScreens transitions rewrite transparencies (round-end screens bypass them,
  binders capture authored transparencies at bind); TextScaled stops at 100 px (FitLine + BigText UIScale); execute_luau
  resets the camera type after a call (start the show in task.spawn); Play captures lag 5-8 s; Edit captures show no
  ViewportFrames / AlwaysOnTop billboards and tweens stop when Studio isn't drawing (match_end/PLAN.md 579-592;
  memory notes). Reduce Motion is ignored game-wide (`HonorReducedMotion`), so `reduced` is normally false.

---

## Unverified / re-check live before building
1. The WIP live copies of the show scripts still equal the 10-13 mirror (the newest copies; checksums match the 10-09
   build, nothing later found). Re-pull ME, T5, RE, RT, MEC, LU before editing.
2. The 3D show was never fully playtested live: look on Tidewater / TestingMap / Starter*, the GUI-inset probe under the
   real top bar, Victory → gun-ready, splat wipes, phone / gamepad, a draw, CTF, < 5 players (match_end/CHANGES 173-180; audit MATCH-12).
3. Whether lobby (never-deployed) players see the show: PLAN D6 says no, but `MatchHud.layers` has no deploy check
   (HUD 2066-2082) and the audit reads LobbyFlow as closing everyone's menus (MATCH-18). Not seen live.
4. Studio trips publish the rotation phase as "Loading" (DF StudioTrip 84-93), and `layers` only shows results for a
   rotation phase "Results" → the show (and maybe the HUD) likely won't play in a Studio trip; real match servers have no
   rotation state. Code reading only; the trip re-test is still owed (matchmaking/build/CHANGES.md 96-98).
5. JudgeReveal timing depends on the AudioConfig drumroll sample length / pitch (RT 90-96); T ≈ 11.05 assumes 2.7 s.
6. Spawn-pad fallback on the Starter arenas (pad on a 4-up deck against a 16-stud wall): never checked for either shot.
7. LOBBY on a match server: only dismisses the show (LobbyFlow disabled) — what the player then sees until the trip is unknown.
8. Timing of a mirrored lifetime attribute vs the MatchResults arrival (sync is task.defer'd after the grant) is untested.
9. `MatchEndShow.spec` has 17 `t.it` blocks in the copy while CHANGES.md:85 says 22 tests (loops / nested cases?).

## Files used (newest copy of each; date = file mtime)
- 10-21 `deathscreen_final/code_map/live/`: MatchMachine, MatchHud, UIController, Preview, Remotes, ScreenPolicy, Catalog,
  CameraConfig, GameplayHUDNew, MatchPlaceReceiver, MatchTripController, StudioTrip, RotationMachine, LobbyController,
  DeathFlow.spec; `top3_show/figma/top3_frame.png`.
- 10-20 `matchmaking/build/`: srv/pull (RotationConfig, MatchConfig, DataService), banner/pull (Keys, SplatWipe,
  UiTemplatesLive.spec, LobbyFlow), banner/code/specs (UiScreens.spec, Contracts.spec), CHANGES.md, srv/CHANGES.md,
  maps/CHANGES.md; `matchmaking/code_map/MAP.md` (pre-build, for the old MatchEnded teleport).
- 10-18 `lobby_camera/code/new/` (CharacterVisualController, KidPoser, PuppetAnimator, CameraController);
  `remove_test_arena/` (CHANGES.md, delete/after RoundEndShow.spec); `tester_build/audit/DIGEST.md`, `tester_build/PLAN.md`.
- 10-17 `loadout_select/build/rarity/after/` (ItemRarity, ItemCatalog), `loadout_select/build/pull/Rarity.lua`.
- 10-15 `settings_inkshot/build/rebind/after/ProfileSchema.lua` (+ its CHANGES.md).
- 10-14 `gameplay_new_live/emote/` (after/EmoteConfig, EmotePoser, CHANGES.md).
- 10-13 `weapons_redesign/code/mirror/`: MatchEndShow, Top5PlayersScreen, RoundEnd, ResultsTimeline, Lineup, MatchEndConfig,
  MvpWinnerScreen, JudgingMeterScreen, MatchScore, Accolades, Types.Match, Keys, Bindings, JudgeModel, MatchPhases,
  Progression / ProgressionService / Rewards / ProgressionConfig, MapManager, MapService, MapConventions,
  MapValidator.StructureRules, AvatarService.TemplateBuilder, AvatarRig, CharacterService, CharacterVisualConfig,
  WeaponConfig, CrateConfig, CrateService, BotService, BotIdentity, LobbyFlow, ModeRigs, MatchEnd specs;
  `inventory/build/S/after/` (CrateService callers).
- 10-09 `match_end/` (PLAN.md, CONTRACT.md, CHANGES.md, code/ previews), `match_end_look/CHANGES.md`,
  `top5players_export/README.md`, `new_map/PLAN.md` (10-08), `ui_motion/CHANGES.md`.
