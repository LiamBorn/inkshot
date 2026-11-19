# INKWAVE match end: plan (MVP → team bars → top 5)

Status: **built and live in WIP (2026-10-09), not yet watched in a real playtest.** Written 2026-10-09 for the WIP
place (116196356143708). What changed, with checksums and rollback: [CHANGES.md](CHANGES.md). The screens are the
user's imported frames: `MVPWinnerScreen`, `JudgingMeterScreen`, `Top5PlayersScreen` (not the MvpScreen /
TopPlayersScreen names below, which were placeholders).

**Decisions: all answered 2026-10-09.** You took every recommendation (§13). The sections below already follow
them.

**Start gate:** you are designing the three UI frames in Figma right now. Building starts when you give the
word, once the frames are in Roblox (§9). Until then nothing in the place changes.

Sources:
- your two reference videos (contact sheets and stills in `frames/`):
  - `Screen Recording 2026-10-07 at 10.49.16 AM.mov` (14.8 s): part 1 (MVP) and part 3 (top 5);
  - `Screen Recording 2026-10-09 at 1.24.52 PM.mov` (5.2 s): part 2 (the bars). It is INKWAVE's own judge.
- a read-only survey of the local script mirror `reference/weapon_showroom/code/mirror` (957 scripts, 2026-10-08).
  Studio wasn't connected today. Later changes (admin panel, coin assist, …) are in their own CHANGES.md files.
  **Re-check every script against the live place before editing it.**

---

## 1. In short

When a round ends, after TIME'S UP! / FINISH!, every player who was in the round sees three parts. The ink wipe
the respawn already uses joins them.

1. **MVP** (about 5 s). The camera cuts to the round's best player, standing in the map with their gun, the
   background blurred. A banner brushes in with "MVP: <name>" and "Score: <n>", and the score counts up.
   The MVP has the highest **match score** of everyone in the round: kills, assists and flags captured add
   points, deaths take some away (§4).
2. **The bars** (about 5 s). The JUDGING bar as today, on your new design. Two team bars race in from both
   ends and fight in the middle while the numbers hide ("??"), then crash together, and the winner's stamp lands.
   The numbers are the stat that decided the round: total **kills** in Team Deathmatch, total **flags captured**
   in Capture the Flag. Turf War keeps its %. (§6)
3. **Top 5** (about 6 s). The camera cuts to the five best players lined up in the map, posed with their guns.
   Each one has a weapon card above them and an award title at their feet ("Mercenary: Got 14 kills!") that
   changes every 2 s, plus a stats card (name, kills, deaths, best streak). Your own slot is marked YOU. (§7)

The map vote then opens, as today. The VICTORY! / DEFEAT results board no longer plays: the top 5 is the last
part, and it takes over the board's LOBBY button and XP / coins (D3, D7).

The three screens are the Figma frames you're making now. On the Roblox side, the code needs a fixed list of
parts (§9.2). You can name the layers that way, or I'll map them at import.

---

## 2. The references, measured

### Video 1: MVP and top 5 (2026-10-07)

| Time | What happens |
|---|---|
| 0.0–1.5 s | The round ends and fades to black. |
| 1.95 s | Cut to the MVP: one avatar posed with an AK in a street of the map. The background is strongly blurred (depth of field). The camera is low, about waist height, looking slightly up. |
| 2.0–3.0 s | The camera pushes in (the character grows about 15 %), then drifts slowly. |
| 3.35 s | All in one frame: a black brush-stroke banner across the right half, behind the character's arm, tilted up about 4°, with "MVP: Milkyway" / "Score: 26" in white heavy italic with a dark outline. |
| 3.35–6.9 s | Hold. |
| 7.0–7.2 s | Black. |
| 7.25 s | The top 5 fades in from dark. The camera pulls back from a close shot to the wide shot (about 0.5 s). |
| 7.4 s | The award titles roll in. They shuffle ("Trickshotter" → "No Scoping") and land at 7.5 s. |
| 7.5–12.2 s | Hold. Five avatars stand in a shallow V: the centre one nearest (biggest), the outer ones further back and turned in. Each has three pieces: a weapon card above the head (dark panel with the gun picture and "Knife VANILLA"), the title at the feet ("Mercenary" + "Got 10 kills!"), and a dark stats card under it (name, then Kills / Deaths / Streak). |
| ~9.45 s, ~11.45 s | The titles swap by a hard cut, about every 2 s. A player with only one title keeps it. |
| 12.3 s | Fade into the map vote. |

The centre slot held A1STEAKO (10 kills), not the MVP Milkyway (26 kills), so that game probably puts the
viewer in the middle. This plan puts rank #1 in the middle (D10).

### Video 2: the bars (2026-10-09, INKWAVE)

Each beat in order:
1. **0.35 s:** the screen dims, "JUDGING..." appears, and the bar comes in with both pills at 0.0 %.
2. **0.7–2.1 s:** the fills race in from the ends while the numbers shuffle.
3. **2.45–3.15 s:** the numbers show "??.?%" while the fronts jostle.
4. **3.5 s:** the fills crash together with a white splash and the numbers land.
5. **3.85 s:** a "LIME WINS!" splat appears under the winner and the loser dims. Hold.

The game's JudgingScreen already does exactly this (reference/judging/CHANGES.md: `JudgeModel` and
`ResultsTimeline` timing, Group 314 art). Part 2 reuses that animation on the new design.

---

## 3. What the game has today

### Server: the end of a round

- **Match phases** (`MatchService.MatchMachine`): … Playing → FinalPhase → **Ended** (2.6 s, TIME'S UP! / FINISH!)
  → **Results** → Resetting.
- **Rotation phases** (`RotationService.RotationMachine`): Round → **Results** (`RotationConfig.ResultsDuration`
  = 12 s) → **Voting** (`VoteDuration` 10 s; it locks 1.5 s after every human has voted) → Loading.
  - MatchService's Results phase lasts ResultsDuration + VoteDuration.
  - After it, every human goes back to the lobby.
  - Bots stay in the round through Results and Voting.
- **Results rows.** `MatchResults` reaches every client right after the Results phase starts. Each row
  (`Types.Match.CombatantResult`) has:
  - Kills, Deaths, Assists, TurfPoints, Medals;
  - Score: the mode's own number (TDM = enemy splats, CTF = captures, Turf War = turf points);
  - DisplayName, AvatarUserId, Left, PlayedSeconds / Participation;
  - Headshots, Dominations;
  - WeaponKills (splats per weapon id), only on rows that splatted.
- **Flags.** Capture the Flag puts each player's `Captures`, `Returns` and `Pickups` in `ModeData.Players`.
  Team totals are in `Teams[i].Score` (TDM: team splats; CTF: captures; Duel: rounds).
- **Today's MVP is INKWAVE's.** `Shared.Modes.Awards.compute` gives the "MVP" medal to the best weighted
  all-round score on the **winning** side. It only appears as a tag on the results board.
- **Not tracked yet:**
  - a player's **best** kill streak (`KillBonus.Streak` is the current streak and resets on death);
  - damage dealt.

### Client: the round end today

`UIController.MatchHud.RoundEnd` plays the whole end on one clock from `MatchHud.Models.ResultsTimeline`, and
fires the sounds from the same frames:
1. **Ended:** the TIME'S UP! / FINISH! stamp, drawn on the JudgingScreen.
2. **Results, T 0:** JUDGING… (`Widgets.JudgeScreen` + `ViewModels.JudgeModel`). The drumroll cue plays at 0.8 s,
   the reveal hit at 3.45 s.
3. **T 4.75 s:** the results board (`Screens.ResultsScreen`: VICTORY! / DEFEAT, both teams' rows, XP and coins,
   LOBBY) with the jingle, until the vote.
4. **The vote:** `Screens.MapVotingScreen`.

Two details matter for this plan:
- `JudgeModel` already has a "Score" kind: whole numbers, and "??" while hidden. Turf War uses the "Turf" kind (%).
  **So the bars already compare team kills (TDM) and flags (CTF) today.** What's new is your design, a unit
  label, the order of the parts and an optional totals strip.
- The round-end screens show with no UiScreens transition (`MatchHud` `ROUND_END_SCREENS`). RoundEnd animates
  every part itself.

### Client: tools to reuse

- **Display puppets.** `CharacterVisualController:CreateDisplayPuppet({ CFrame, CombatantId | UserId, WeaponId?,
  Skin?, Color?, Emote?, Parent? })` makes a posable copy of any combatant's avatar holding their gun.
  - Methods: `SetCFrame`, `SetEmote("Victory" | "Defeat" | "None")`, `PlayAction`, `SetAim`,
    `SetWeapon(id, skin)`, `Destroy`.
  - Its header already lists a "results podium" as a use. The lobby avatar, the locker and the weapon showroom
    use it.
  - Cost (measured in the Chat 48 work): 3–5 ms to clone an avatar, 10–18 ms for it to enter the Workspace.
    Build puppets one per frame, ahead of time.
- **Camera hand-off.** `CameraController:SetMode("Scripted", instant)` gives the camera to another system.
  MapController's diorama and the showroom already write it themselves.
- **Showroom pieces** (`LobbyController.Showroom`):
  - a lighting preset that is restored exactly on exit;
  - `Showroom.Turntable.fit(...)`, which fits a model into a given screen area (camera distance + side shift).
  - Both suit the MVP shot.
- **Ink wipe.** `Client.UI.GooWipe` is the respawn's ink wipe (on `InkSplatterScreen.Screen.GooWipe`): ink closes
  in, then a glowing hole opens. Use it between the parts.
- **Gun pictures.** `MatchHud.WeaponIcon` renders a gun into a ViewportFrame, as a white "Sketch" or in full
  colour. It will draw the weapon cards.
- **INKWAVE's podium.** The local INKWAVE clone (main, 3e9b550) has a results podium in `src/game/showcase.js`
  (`SLOTS`): centre front, sides stepped back and turned in. The line-up spacing below borrows it.
- **Fast test endings.** Admin commands: `\time <s>`, `\endround`, `\skip`.

---

## 4. Score and MVP

### 4.1 Match score

New shared, pure module `ReplicatedStorage.Shared.Modes.MatchScore`:

```
Score = 100 × kills + 50 × assists + 300 × flags captured − 25 × deaths     (never below 0)
```

- **Weights:** they live in one table, `Shared.Config.MatchEndConfig.Score`. Decided (D1): 100 / 50 / 300 / −25,
  never below 0.
- **Flags captured:** `ModeData.Players[i].Captures` in Capture the Flag; 0 in the other modes.
- **Ties:** more kills, then fewer deaths, then more assists, then more flags, then the lower CombatantId.
  That order is stable and the same on every client.
- **Who counts** (decided, D2): every row in the round, on both teams, bots included. Rows with `Left = true`
  (players who left) are out.
- **MVP** = rank 1. When nobody scores above 0 there is no MVP, and part 1 is skipped.
- **Top 5** = ranks 1–5, or fewer when the round had fewer players.

Example with the defaults:

| Player | Kills | Assists | Flags | Deaths | Score |
|---|---|---|---|---|---|
| A | 20 | 5 | 0 | 12 | 2000 + 250 − 300 = **1,950** |
| B | 14 | 10 | 2 | 6 | 1400 + 500 + 600 − 150 = **2,350** → MVP |
| C | 22 | 2 | 0 | 20 | 2200 + 100 − 500 = **1,800** |

### 4.2 Server side

`MatchMachine._finishRows` already post-processes every row. It will also add a new optional
`MatchResults.Showcase` block:

```lua
Showcase = {
	Mvp = 12,                  -- CombatantId, or nil (nobody scored)
	Top = { 12, 4, 7, 2, 9 },  -- ranks 1..5
	Entries = {
		[12] = { Score = 2350, Captures = 2, BestStreak = 8, WeaponId = "InkAK", Skin = "InkAK_Koi",
			Awards = { "Mvp", "Mercenary", "Unstoppable" } },
		-- one entry per ranked player
	},
}
```

- **Computed once on the server** with the pure modules, so every client shows the same MVP and the same titles.
- **BestStreak:** `KillBonus` gains `Best`, the highest `Streak` reached.
- **WeaponId:** the weapon with the most splats in `WeaponKills`, primaries before the grenade. With no splats,
  the loadout's primary. **Skin:** that weapon's equipped skin (nil = the display puppet's default).
- **One MVP everywhere:** the "MVP" medal moves to this MVP, so the old board's tag and the match history agree.
- **Why a separate block:** new row fields would break `TurfWarMatchFlow.spec`'s row `toEqual`, and
  `MatchResults.Sanitize` rebuilds rows field by field. Moving the medal still changes medals, so the specs that
  pin them need updating.

---

## 5. Part 1: MVP

### Stage

- **Where:** in the round's map, which is still loaded. Each map gets an optional `Showcase` folder of invisible
  markers:
  - `MvpSpot` (where the feet go; the MVP faces its LookVector) and `MvpCamera` (the camera CFrame, with a
    `FieldOfView` attribute);
  - `LineupSpot` (the centre of the top-5 line) and `LineupCamera`.
- **No markers:** use the MVP's team spawn pad.
  - The map rules guarantee a pad is level, has at least 5.8 studs free above it, and faces the map centre.
  - The camera goes in front of the pad at a fixed distance and height, pulled in by a raycast so it never sits
    inside a wall.
  - Decided (D5): per-map markers with this spawn-pad fallback.
- **Feet:** snapped to the floor with a ray from above. The painted ink stays and makes a good backdrop.

### Character

- **The MVP:** a display puppet with their avatar, main gun and skin (§4.2), in their team's ink. It plays the
  **Victory** emote once, then stands gun-ready, turned slightly toward the camera.
- **Everything else is hidden on this client during the shots:** the live puppets (players and bots, yours
  included) and name tags. This needs a new additive `CharacterVisualController:SetLiveHidden(hidden)`; they come
  back afterwards.

### Camera and look

- **Hand-off:** `CameraController:SetMode("Scripted", true)` under the wipe. The show then writes the camera every
  frame, at the render step after the camera's, as MapController does.
- **Framing:** the MVP fills the area the MVP frame leaves free. The design marks it with an invisible
  `CharacterArea` frame; without one, the left 55 % of the screen. The fit uses the showroom's `Turntable.fit` math.
  A long lens (FOV about 40°) compresses and blurs the background like the reference.
- **Motion:** push in from 1.15× to 1× distance over 1.0 s (ease-out), then drift 0.3 studs/s sideways. With
  reduced motion there's no push and no drift.
- **Look:** a `DepthOfFieldEffect` (focus on the MVP, InFocusRadius about 8, FarIntensity about 0.7) plus a light
  `ColorCorrection`. Lighting is snapshotted first and restored exactly afterwards, as the showroom does.

### Screen (`MvpScreen`, your frame)

| T (from the MVP cut) | Beat |
|---|---|
| 0 | The wipe reveals the shot. |
| 1.0 | The banner brushes in left to right (0.25 s), with cue `MvpReveal`. |
| 1.1 | "MVP" and the name slam in (scale 1.3 → 1, 0.3 s). |
| 1.35 | The score counts up from 0 to N (0.6 s, with ticks). |
| 1.6 | Optional stat chips pop in one by one (kills, assists, deaths, flags). |
| 4.8 | The wipe covers it. |

In the reference the banner appears in a single frame. The short brush wipe was the recommended upgrade, so it's
in. Making it instant is one timing value in `MatchEndConfig`.

---

## 6. Part 2: the bars

- **Animation:** the same JUDGING animation and timing as today (drumroll at 0.8 s, hit at 3.45 s, stamp), on
  the new frame.
- **Numbers:** the stat that decided the round, so the bar's winner is always the real winner.

  | Mode | Number | Unit label |
  |---|---|---|
  | Team Deathmatch | team kills (`Teams[].Score`) | KILLS |
  | Capture the Flag | flags captured | FLAGS |
  | Duel | rounds won | ROUNDS |
  | Turf War | turf % (unchanged) | % |
  | Free-for-all, Gun Game | no teams, so part 2 is skipped | |

  Kills can't decide the bar in Capture the Flag: a team can win on flags with fewer kills, and the bar would
  then show the loser ahead.
- **"Anything else"** (decided, D4): if the frame has room, a `Totals` strip under the bar shows each team's
  other totals (kills, assists, flags…) after the hit. Without one, only the deciding stat shows.
- **A draw:** both bars stop level and an "IT'S A TIE!" stamp lands in the middle, as today.
- **Team inks:** the left side is the viewer's team, as today. Art that should take a team's colour must be white
  (§9.1).
- **Code:**
  - `JudgeModel` gains a `Unit` (from a per-mode table, `MatchEndConfig.JudgeStat`) and the totals.
  - `JudgeScreen` binds the new design and keeps the Group 314 binding for rollback, detecting which one it has,
    as the lobby and death screens do.
- **The end callout:** TIME'S UP! / FINISH! is drawn on the JudgingScreen's stamp today. Either the new frame
  keeps a stamp (winner splat + label), or the callout moves to its own small part.

---

## 7. Part 3: top 5

### Line-up

- **Who:** five display puppets (fewer with fewer players), ranked as in §4.1.
- **Where they stand:**
  - #1 in the centre, nearest the camera;
  - #2 left and #3 right, 6 studs out, 1.5 studs back, turned in 12°;
  - #4 far left and #5 far right, 12 studs out, 3 studs back, turned in 20°.

  That's INKWAVE's podium shape, widened for Roblox avatars. Fewer than five stay centred. Decided (D10):
  #1 in the centre.
- **Built ahead:** during the bars, hidden, one per frame, so the cut never hitches.
- **Poses:** #1 plays Victory and the others stand gun-ready. A light breathing sway keeps it from looking like a
  freeze-frame.
- **Camera:** frames all five plus the cards above and below them, fitted to the frame's `LineupArea` (else the
  whole screen). It enters on a close shot and pulls back to the wide shot in 0.6 s, as in the reference, then
  orbits slowly ±2°.

### Slots (`TopPlayersScreen`, your frame)

- **Layout:** `Slot1`–`Slot5` are the ranks, and each slot follows its puppet every frame.
  - The code projects the puppet's head and feet onto the screen. The weapon card goes above the head, and the
    title and stats card go at the feet.
  - Slots scale with distance, so the centre slot comes out biggest, as in the reference.
  - The design's positions only set the look at 1080p.
- **Weapon card:** the gun picture (`WeaponIcon`, full colour) and the gun's name, plus the skin's name when they
  wear one.
- **Title and reason:** from the award list (§7.1).
  - On entry the titles shuffle for 0.3 s (a slot-machine roll with a tick) and land.
  - After that they cut to the next title every 2 s. A player with one title keeps it.
- **Stats card:** name, Kills, Deaths, Streak (best). If your design shows Assists, Flags or Score instead of
  Streak, swap it.
- **YOU:** your slot gets the YOU tag or outline. If you're not in the top 5, an optional `YouRow` pill at the
  bottom shows your rank and score ("#8 · 1,250").
- **LOBBY** (decided, D7): `LobbyBtn` skips to the lobby, like the board's LOBBY did. It's the only skip button in
  the show, and it gets the gamepad's default selection.
- **XP and coins** (decided, D3): `XpStrip` shows +XP and +coins counting up, with the level bar and the
  LevelUp / XpTick cues the board used to play. Without an `XpStrip` in the frame, they count up in the lobby's
  coin counter instead.

### 7.1 Awards

New shared, pure module `Shared.Modes.Accolades`. Each top-5 player gets up to 3 titles they qualify for, best
first. Decided (D8): this list. It's plain data, so names can still change at any time. It avoids Nintendo terms
(IP review).

| Title | Reason text | Rule |
|---|---|---|
| MVP | Top score! | the MVP |
| Mercenary | Got N kills! | kills ≥ 5 |
| Team Player | N assists! | assists ≥ 4 |
| Flag Runner | Captured N flags! | captures ≥ 1 |
| Flag Guardian | Returned N flags! | returns ≥ 2 |
| Headhunter | N headshot kills! | headshots ≥ 3 |
| Unstoppable | N kill streak! | best streak ≥ 5 |
| Dominator | Dominated N times! | dominations ≥ 2 |
| Survivor | Only N deaths! | deaths ≤ 2 and kills ≥ 3 |
| Sharpshooter | N sniper kills! | sniper kills ≥ 3 (WeaponKills) |
| Demolisher | N rocket kills! | RPG kills ≥ 3 |
| Close Quarters | N shotgun kills! | shotgun kills ≥ 3 |
| Top 5 | Top 5 finish! | fallback, always qualifies |

A "Bruiser: Dealt N damage!" title like the reference's needs a new stat; damage dealt isn't tracked yet.

---

## 8. One timeline

### 8.1 Beats

T = seconds from the start of the rotation's Results phase.

| T | Beat |
|---|---|
| −2.6 | Ended, unchanged: TIME'S UP! / FINISH!. |
| 0.0 | The ink wipe (viewer's ink) covers the screen; the MVP stage is built under it. |
| 0.45 | The wipe opens on the MVP shot. |
| 1.45–2.1 | Banner, name, score count-up (§5). |
| 5.25 | The wipe covers; the MVP puppet is removed. |
| 5.6 | Judge T 0: JUDGING…; bar in at +0.45, drumroll at +0.8, hit at +3.45, then the stamp. |
| 10.8 | The wipe covers; the line-up (built during the judge) appears under it. |
| 11.25 | The wipe opens: camera pull-back, slots pop in from #5 to #1 (0.1 s apart, cue `LineupPop` each), titles roll and land. Players in the round hear the Victory / Defeat / Draw jingle. |
| 13.25, 15.25 | Titles cut to the next. |
| 17.5 | The vote opens. No results board before it (D3). |

- **Durations:**
  - `RotationConfig.ResultsDuration` goes from 12 to **17.5**.
  - `MatchConfig.PhaseDurations.Results` (non-rotation matches) becomes 17.5 too.
- **One clock:** the parts become new stages in `ResultsTimeline` (`Mvp`, `Judge`, `Lineup`), with the judge's
  beats shifted by its start, so the drums and the pictures stay on one clock. Skipped parts close the gap: with
  no MVP the judge starts at 0; with no teams there's no judge.
- **The board is switched off, not deleted** (D3): `MatchEndConfig.Board = false` keeps `ResultsScreen` registered
  and bound, but the timeline never opens it. Rolling back is that one flag (plus 12 s on the durations).
- **Between parts** (decided, D9): the ink goo wipe, in the viewer's ink.
- **Sounds:**
  - New cues in `AudioConfig`: `MvpReveal`, `LineupPop`, `TitleTick`, `WipeIn`. They reuse existing samples
    (Cymbal, Coin, Victory) until you pick sounds.
  - `MusicDirector` follows the shifted judge.
- **Interruptions:** LOBBY, the vote taking over, or the HUD hiding all stop the show:
  - the puppets are destroyed and the live puppets come back;
  - lighting and camera are restored;
  - a drumroll still rolling stops (RoundEnd's existing interrupt path).

### 8.2 Who sees it

- **Players deployed in the round when it ended** (they have a results row): the whole show.
- **Players waiting in the lobby** (decided, D6): nothing changes; they stay in the lobby.
- **Free-for-all and Gun Game:** MVP and top 5, with no bars.

---

## 9. The Figma frames (being made now)

### 9.1 Design notes for the frames

- **Size:** 1920 × 1080, one frame per screen.
- **Leave the 3D areas empty.** The game camera shows through there:
  - MVP: the character's area (the reference puts the character left of centre and the banner on the right);
  - top 5: the middle band, where the five characters stand.
- **Live text:** keep every text a live text layer (name, score, titles, stats), so it becomes an editable
  TextLabel. Test with a long name (20 characters) and a big number ("Score: 12,450").
- **Team colour:** art that should take a team's ink must be white or grey, with glosses on separate layers. The
  game tints it, as the HUD and death screen do. Art that stays one colour can stay coloured.
- **Big numbers:** numbers over about 100 px tall at 1080p (the bars' numbers) are drawn with image glyphs
  (BigText). Tell me the font if it isn't Fredoka.
- **Layer names that help** (I can rename at import otherwise; never name a layer "Name"):
  - MVP: `Banner`, `Title`, `PlayerName`, `Score`;
  - bars: `LeftTeam` / `RightTeam`, `Bar`, `LeftFill` / `RightFill`, `LeftMarker` / `RightMarker`, `Stamp`, `Unit`;
  - top 5: `Slot1`–`Slot5`, each with `WeaponCard`, `Title`, `Reason`, `Card` { `PlayerName`, `Kills`,
    `Deaths`, `Streak` } and `YouTag`.

### 9.2 Part contract (what the code reads)

**MvpScreen**
- Required:
  - `Screen.Banner`: the art; add an `InkTint` attribute if it's white;
  - `Screen.Banner.Title` ("MVP"), `.PlayerName` and `.Score`: texts (Shadow + Text pairs are fine).
- Optional:
  - `Screen.Banner.Stats.{Kills,Assists,Deaths,Flags}`;
  - `Screen.CharacterArea`: an invisible frame marking where the character goes.

**JudgingScreen** (the new design keeps the same ScreenGui name; Group 314 is parked as
`Drafts.JudgingScreen_Group314`)
- Today's parts:
  - the `Judging` title and its dots;
  - `LeftTeam` / `RightTeam` (pill + number container);
  - `Bar.Track.LeftFill` / `RightFill`, each with an `Ink` image;
  - `LeftMarker` / `RightMarker`;
  - `Bar.Splash`;
  - `Judging.Stamp` (`Splat` + `Label`);
  - `Screen.Backdrop`.
- New, optional: `LeftTeam.Unit` / `RightTeam.Unit`, `Totals`.

**TopPlayersScreen**
- Required: `Screen.Slot1`–`Slot5`. Each slot has:
  - `WeaponCard` { `Icon`, `WeaponName`, optional `Skin` };
  - `Title` and `Reason`;
  - `Card` { `PlayerName`, `Kills`, `Deaths`, `Streak` };
  - optional `YouTag` and `Rank`.
- Required since D7: `LobbyBtn`. If the frame has none, I'll ask you to add one, or reuse the board's LOBBY art.
- Wanted since D3: `XpStrip` (+XP, +coins, level bar). Without one, XP and coins count up in the lobby instead.
- Optional: `LineupArea`, `YouRow`.

### 9.3 Import (step M1)

- **The pipeline:** each frame goes to `StarterGui.UI.Drafts.<Screen>` through the figma_import pipeline:
  - AnchorPoint 0.5 on everything, with the Center / TextFrames META options;
  - FitLine labels with no UITextSizeConstraint;
  - team-tinted white art;
  - layout checks at 11 sizes (667×375 up to 4K).
- **If you import them yourself first,** I start from what's in Drafts and only map the names.
- **Fresh reads:** re-read the Figma nodes right before building, because you edit while imports run.
- **Going live:**
  - add both new screens to `Keys.UiScreens` and `ScreenPolicy`, in the Results layer: MvpScreen Order 3 →
    DisplayOrder 50, TopPlayersScreen Order 4 → 51 (check both are unique);
  - update the screen count in `UiScreens.spec`, `Contracts.spec` and `UiTemplatesLive.spec` (14 → 16);
  - add both to `MatchHud`'s `ROUND_END_SCREENS`.

---

## 10. Code changes

Server and shared:

| Script | Change |
|---|---|
| `Shared.Config.MatchEndConfig` (new) | score weights, timeline beats, judge stat per mode, award thresholds, line-up spacing, camera numbers |
| `Shared.Modes.MatchScore` (new, pure) | score, ranking, MVP, top 5 |
| `Shared.Modes.Accolades` (new, pure) | award table; `pick(entry, context) -> { { Title, Reason } }` |
| `MatchService.MatchMachine` | `KillBonus.Best`; `_finishRows` builds `results.Showcase`; the MVP medal follows the new MVP |
| `Shared.Types.Match` | `MatchResults.Showcase?` and a `ShowcaseEntry` type |
| `Shared.Config.RotationConfig` | `ResultsDuration` 12 → 17.5 |
| `Shared.Config.MatchConfig` | the non-rotation Results length, from the new timeline |
| maps (TidewaterPlaza, TestArena, TestingMap) | `Showcase` markers |

Client:

| Script | Change |
|---|---|
| `MatchHud.Models.ResultsTimeline` | Mvp / Judge / Lineup (/ Board) stages, wipes, new cues |
| `MatchHud.RoundEnd` | runs the stages and owns a `MatchEndShow` |
| `MatchHud.MatchEndShow` (new) | stage spots, display puppets, camera, depth of field, hiding the live puppets, exact restore; `Prepare / Step / Release` |
| `MatchHud.Models.Lineup` (new, pure) | slot positions, camera fit, screen projection of the slots |
| `MatchHud.Screens.MvpScreen` (new) | binds MvpScreen |
| `MatchHud.Screens.TopPlayersScreen` (new) | binds TopPlayersScreen: slots follow puppets, title roll and cycle, YOU |
| `Widgets.JudgeScreen`, `ViewModels.JudgeModel` | the new design (detected), unit label, totals |
| `MatchHud` | the new screens in `wanted` and `ROUND_END_SCREENS`; LOBBY from the top-5 screen (the existing `OnLobby` / dismissed-results path); `IsResultsShowing` / `GetResultsButtons` (read by `UIController` and `Menus`) report the show and the top-5 screen's `LobbyBtn` instead of the board |
| `MatchHud.Screens.ResultsScreen` | unchanged, but no longer opened (`MatchEndConfig.Board = false`); its XP count and LevelUp cue logic is reused by the top-5 screen's `XpStrip` |
| `LobbyController` (only if the frame has no `XpStrip`) | the round's +coins count up on the lobby's coin counter when the player gets back (`SetCurrency`); it's at 199 of 200 locals, so new state goes in a table |
| `CharacterVisualController` | `SetLiveHidden(hidden)` (additive) |
| `AudioController.MusicDirector`, `Shared.Config.AudioConfig` | the shifted judge; new cues |
| `UIController` DevBridge | Scene "MatchEnd" { T, Mode, Players } with fake results, for previews |
| `Keys`, `UiScreens.ScreenPolicy` | the two new screens |

Specs, new or changed:
- new: `MatchScore.spec`, `Accolades.spec`, `MatchEndShowcase.spec` (rows → Showcase), `Lineup.spec` (projection
  math), `MvpScreen.spec` and `TopPlayersScreen.spec` (with injected templates);
- changed: `ResultsTimeline` beats, `RoundEnd`, `JudgeModel` units, the screen counts, `TurfWarMatchFlow` and the
  medal specs.

No new client-to-server remote is planned; LOBBY already exists.

---

## 11. Edge cases

- **One team empty, or nobody scored:** the MVP is skipped; the bars and the top 5 still play.
- **Fewer than 5 players:** the line-up centres the ones present.
- **The MVP or a top-5 player left the server:** they aren't ranked (D2).
- **The viewer is splatted when the round ends:** the death cam lets go (Scripted, instant), and the death screen
  hides with the HUD, as it does at results today.
- **Avatars still loading:** the display puppet shows the Default avatar and swaps when the template arrives.
  Building under the wipe hides the swap.
- **Slow devices:** puppets are built one per frame during the part before. On Low quality, no depth of field.
- **Phones:** the slots shrink with their projected size, the weapon card hides below a minimum size, and the
  line-up camera widens on tall or narrow screens.
- **A map with a bad showcase spot:** a `ShowcaseCheck` in MapCheck warns when the camera ray hits something or
  the spot isn't level.
- **Studio previews:** Edit-mode captures don't show ViewportFrames, and tweens stop when Studio isn't drawing.
  Timed specs need the NumberValue probe.

---

## 12. Build order (after your word)

| Step | What | Done when |
|---|---|---|
| M1 | Import the three frames to Drafts (or map yours); checks at 11 sizes; screenshots to you | you OK the look |
| M2 | MatchScore, Accolades, Showcase in the results, new durations | specs pass; a real round's Showcase printed |
| M3 | The bars on the new JudgingScreen (unit labels, totals) | Edit preview at fixed T, for TDM and CTF |
| M4 | MVP: stage, puppet, camera, depth of field, MvpScreen | Edit preview, plus a playtest round end (`\time 10`) |
| M5 | Top 5: line-up, slots, award roll and cycle, YOU | preview and playtest, including the phone layout |
| M6 | One timeline: sounds, wipes, skip / LOBBY, XP strip, the board switched off, hand-off to the vote | full suite; TDM and CTF round ends played through to the vote |
| M7 | Promote the drafts to live (Keys, ScreenPolicy, spec counts), park the old screens in Drafts, write CHANGES.md | full suite with 0 failed |

How each step is checked:
- **Edit-mode previews** through the DevBridge Scene at a fixed T, with the puppets in a non-Archivable preview
  folder.
- **Then a playtest:**
  1. deploy into the rotation round (`LobbyController.DevBridge:Invoke("Action", "Deploy")`);
  2. end it with `\time 10`;
  3. watch through to the vote.
- **Cases to try:** a splatted end, a draw, fewer than 5 players.
- Tell you after match playtests (they add XP to the Studio profile).

---

## 13. Decisions (answered 2026-10-09)

You said "go with your recommendations for all the decisions", so every row below is the recommended choice.

| # | Question | Decided | Not chosen |
|---|---|---|---|
| D1 | Score points | Kill 100, Assist 50, Flag 300, Death −25, never below 0 | other weights; deaths only as a tie-break |
| D2 | Who can be MVP / top 5 | everyone in the round, both teams, bots too; leavers out | winners only (INKWAVE's MVP); humans only |
| D3 | The VICTORY! / DEFEAT board (rows, XP, coins, LOBBY) | retired (switched off by config, not deleted), so the top 5 is the last part. XP and coins go on the top-5 screen's XpStrip, else they count up in the lobby. LOBBY moves to the top-5 screen | keep it after the top 5 (+12 s) |
| D4 | What the bars count | the stat that decided the round (TDM kills, CTF flags), plus a totals strip when the frame has room | one combined team score |
| D5 | Where the shots happen | per-map Showcase markers, with the spawn pad as fallback | one shared stage away from the maps |
| D6 | Lobby players at a round end | they stay in the lobby | they're pulled into the show |
| D7 | Skip button | LOBBY on the top-5 screen only | on every part; none |
| D8 | Award titles | the §7.1 list | your own names (still easy to change later) |
| D9 | Between parts | the ink goo wipe | black cuts, like the reference |
| D10 | Line-up order | #1 centre, #2 left, #3 right, #4 / #5 outside | you in the centre (like the reference); ranked left to right |

---

## 14. Gotchas from earlier work

- **Sync risk:** Rojo / InkSync may overwrite Studio-only edits. Keep local copies and a CHANGES.md under
  `reference/match_end/`.
- **Shared Studio:** several sessions use WIP at once. Announce the scripts you'll edit, check the checksum
  before every push, and ask before playtests. One ChangeHistory recording left open blocks every session, so
  pcall every body and always finish the recording.
- **Transparencies:** UiScreens transitions write transparencies back when they end. Keep the round-end screens
  out of them (`ROUND_END_SCREENS`), set placeholders at bind time, and clone template parts once, at bind.
- **Text over 100 px:** use FitLine plus a UIScale; TextScaled stops at 100.
- **LobbyController** is at 199 of Luau's 200 locals. Put new state in a table.
- **Camera in tests:** execute_luau resets the camera type at the end of a call if the camera changed. Start the
  show from a short call (task.spawn) and observe it in later calls.
- **Captures lag:** Play-mode screen captures run 5–8 s behind. Time animations with a frame log.
