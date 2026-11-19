# Code map for the final gameplay HUD motion plan (read 2026-10-21)

Read-only pass. Nothing in Studio or the project was changed.

## Source of truth: Studio was CLOSED
- `list_roblox_studios` returned no studio on every try (about 30 tries, 10:28 to 10:47 EDT); only the StudioMCP helper runs. The last
  Studio log (`~/Library/Logs/Roblox/0.743.0.7431133_20261020T211441Z_Studio_78fc8_last.log`) ends with the app closing at 07:55 EDT.
- **Every fact below comes from the newest local copies**, not Studio; later pushes are not seen. The files the brief named
  are the newest copies (no newer local version exists); they could not be compared with Studio.
- Aliases (paths under `reference/`; line numbers are those files' lines):

| Alias | Local file (date) | Studio script |
|---|---|---|
| GHN | `gameplay_hud_trythis/build/weapons/code/GameplayHUDNew.lua` (89897 B, 10-19) | `…MatchHud.Screens.GameplayHUDNew` |
| TRY / CARDS / SF | `gameplay_hud_trythis/build/fixes2/code/Trythis.lua` (10-19), `Cards.lua` (10-20), `StripFeed.lua` (10-19) | `…GameplayHUDNew.Trythis` / `.Cards`, `…Screens.GameplayScreen.StripFeed` |
| MH / GS | `gameplay_hud_trythis/build/feed/code/MatchHud.lua` (130801 B), `GameplayScreen.lua` (228640 B), 10-19 | `…UIController.MatchHud`, `…Screens.GameplayScreen` |
| ST / HC / HM / KF | `gameplay_hud_trythis/build/lead/pull/Store.lua`, `feed/pull/HudCallouts.lua`, `lead/pull/HudMotion.lua`, `feed/pull/KillFeats.lua` (pulled 10-19) | `…MatchHud.Store`, `…Screens.HudCallouts`, `…MatchHud.HudMotion`, `…MatchHud.Models.KillFeats` |
| KBM | `gameplay_hud_new/build/lead/pull/KillBarModel.lua` (10-16) | `…MatchHud.Models.KillBarModel` |
| MM / RC / MC / KEYS | `matchmaking/build/srv/pull/MatchMachine.lua`, `pull/RotationConfig.lua`, `after/ModeCatalog.lua`, `after/Keys.lua` (10-20) | `ServerScriptService.Server.Services.MatchService.MatchMachine`, `ReplicatedStorage.Shared.Config.RotationConfig`, `…Shared.Modes.ModeCatalog`, `…Shared.Types.Keys` |
| LOBBY / LC | `matchmaking/build/banner/after/HudNew.lua` (10-20), `LobbyController_v3.lua` (10-21) | `…LobbyController.Screens.LobbyScreen.HudNew`, `…LobbyController` |
| SRV16 | `gameplay_hud_new/build/server/after/` SpecialConfig, SubWeaponConfig, SpecialService, BombService (10-16) | as named |
| M13 | `weapons_redesign/code/mirror/<dotted name>.lua` (10-13 near-full mirror) | as named |

`…` = `StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController`. Rects come from the template build scripts
(`gameplay_hud_trythis/build/lead/template_trythis.lua`, the Figma import plans `gameplay_hud_trythis_figma_export/plan_fixed.lua`
and `gameplay_hud_new_figma_export/plan_fixed.lua`, `gameplay_hud_new/build/lead/code/template_v3.lua`) and the spec copies
in `gameplay_hud_trythis/build/weapons/code/specs/`. All 1920 × 1080 design px, AnchorPoint 0.5.

## 1. Kill streaks for every player

**Where / data**
- Server: MM `HandleElimination` 2805-2873. Kills / Deaths / Assists are written as record attributes
  (`_addStat` → `_writeStat` 2994-3000: `record:SetAttribute(STAT_ATTRIBUTES[stat], value)`; `STAT_ATTRIBUTES` 341-347).
  The streak is tracked **server-side only**, in `match.KillBonus[id] = { Headshots, Dominations, Streak, Best }` (type 89):
  `victimBonus.Streak = 0` (2835), `entry.Streak += 1` / `entry.Best = math.max(entry.Best, entry.Streak)` (2844-2845),
  `if KillRewards.isDominating(entry.Streak) then entry.Dominations += 1` (2849-2850). It is never replicated: it only reaches
  results rows (Dominations, Showcase `BestStreak`). KEYS `CombatantAttributes` has no `Streak` key.
- Events: `CombatantEliminated` goes to every client (M13 DamageModel 755 `env.FireAll("CombatantEliminated", event)`), payload
  `VictimId, KillerId?, AssistIds, SourceKind, WeaponId?, SubWeaponId?, SpecialId?, Headshot?, KillerName?, VictimName?, Position, ServerTime`.
- Client Store per combatant (ST `Combatant` 34-70): `Kills, Deaths, Assists, Alive, HP/MaxHP, Ink, SpecialCharge, SpecialReady,
  SpecialLockedUntil, GrenadeLockedUntil, SpecialId, WeaponId, Weapons, Skins, AvatarUserId, UserId, TeamId, TitleId…`. **No Streak,
  no per-player Score field.** Per-combatant mode score lives in `Store.Match.CombatantScores[id]` (ST 83, filled by `OnScores` 545-555).
- Client streak that already exists for everyone: KF (`MatchHud.Models.KillFeats`) is fed every elimination of the match and
  keeps `_streaks` for **all** combatants (KF 69 `self._streaks[victim] = 0`, KF 73 `self._streaks[killer :: number] =
  (self._streaks[killer :: number] or 0) + 1`); `:Streak(id)`
  (KF 122-124) answers for anyone. MH owns one (`self._feats`, MH 328 / 459), resets it per MatchId (`noteMatch`, MH 1847).
  FXController keeps a second copy for coins (M13 FXController 215, 683-695 via `KillRewards.advanceStreak`).
- KillFeats (KF 1-19, 85-109), computed on each client: Double / Triple / Quad Splat, Multi Splat (chain, 4.5 s window),
  Shutdown (victim streak ≥ 3), Revenge, "Splat Streak xN" (every 5), First Splat. **Lines are produced only for the viewer's
  own splats** (KF 81: `if localId == nil or not credited or killer ~= localId then return lines`). Payload `{ Text, Kind }` →
  `HudCallouts:Banner(line.Text, line.Kind, now)` (MH 1902-1909). Nobody sees another player's feats; no Notify exists for feats.
  (Server-side QuestFeats counts Splat/DoubleSplat/Dominating/Revenge/Assist for quests only.)

**Hook points**
- Cleanest authoritative hook: in MM `HandleElimination` next to 2835 / 2844 write a record attribute (e.g. `Streak`, maybe
  `BestStreak`) the way `_writeStat` does, reset it in `_resetStats` (3002-3007); add the key to KEYS and to ST `apply()` +
  `ROSTER_FIELDS` (ST 144-154, 217-311). Bindings already copies every record attribute into the Store (M13 Bindings `watchRecord`).
- No-server option: expose `MatchHud._feats:Streak(id)` to GameplayHUDNew (Step info or a getter). Caveat: a client that joined the
  server mid-round missed earlier eliminations; it counts killers outside the match roster too.

## 2. Coin rewards during a match

**Flow**: the server pays coins **only at match end**. Mid-match "+coins" are computed on the client from the elimination.
1. `CombatantEliminated` → MH `_onEvent` 1887. If the viewer is the killer (1915): `reward = KillRewards.forSplat(event.Headshot == true,
   self._feats:Streak(localId), store.Match.ModeId)` (1917) → `coinFeed:OnReward(reward.Lines, now)` (1923). Else if
   `KillRewards.isAssist(event, localId)` (1926): `KillRewards.forAssist(...)` → `OnReward` (1929-1934).
2. Payload = KillRewards Lines `{ { Kind = "Splat"|"Headshot"|"Dominating"|"Assist", Label, Amount } }` (M13 KillRewards 35-47).
   **All lines of one kill arrive in one call with the same `now`** (splat line first, then the bonus lines, 101-107).
3. GHN `OnReward` 1667-1707: one clone per line of `CoinFeed.Line1` (Splat, Dominating) or `Line2` (Headshot, Assist) (`COIN_ICON` 148),
   text `"[+%d Coins] %s"` (`coinText` 363-366; words `CoinWords` 147: Kill / Headshot / Dominating / Assist), newest inserted at index 1, max
   `CoinMax` 4 (109). `stepCoins` 1709-1745: new line at Line2's Y (bottom), older ones spring up `CoinStep` 36 px (rate 14/s), stamp in
   (`stampAt(age, 1.45)`), drip away after `CoinLife` 3 s (sink + fade 0.4 s); the frame takes HudMotion's "Feed" pose.
- Kinds and amounts (M13 ProgressionConfig `CURRENCY` 74-85; KillRewards 9-18, 96-145):
  Splat `PerSplat` 5 · Headshot `PerHeadshot` +3 · Dominating `PerDominating` +5 for the splat that makes the streak exactly 3
  (`KillBonuses.DominatingStreak` 99-101; once per streak) · Assist ("Assisting") `PerAssist` 3. `ModeOverrides` is empty.
  Not shown mid-match (paid at the end through `RewardGranted`, M13 Rewards 7-9): Win 200 / Loss 80 (× participation share, draw 0.5),
  PerTurfPoint 0.05, PerMedal 20, PerLevelUp 150. Streak banners, Double/Triple, Shutdown, Revenge, First Splat and flag captures pay
  **nothing**. Quests pay 250 / 500 / 1000 coins (M13 QuestConfig 25-28) at completion, which can be mid-match (see 3).
- "p" in "+5p" = **coins** (M13 KillRewards 3-7 "+200p … how much coins they are getting"; CombatTextScreen 771
  `"+" .. thousands(amount) .. "p"`). That side feed (CombatTextScreen.PointsFeed) is switched off on this layout (MH 886-890, 955-959);
  the CoinFeed replaces it. `MatchScoreUpdated` no longer pops anything (MH 1938-1941).
- Coin drop: M13 FXController 11-18, `noteCoins` 683-695, `spawnCoins` 652-679: the same KillRewards amounts, drawn as
  `CoinDrop.pieces(earned)` gold pieces from the victim's death burst (bonus = a second fountain); `onCoinCollected` 1841 only plays a
  particle + sound. Purely visual; collecting changes no balance.

**Hook points**: GHN `OnReward(lines, now)` is the one entry; a new design keeps that method. To show the payout a kill really adds,
nothing on the server needs to change (the client formula = the payout formula). Splat and assist can't both happen for one event.

## 3. Currency balance ("coins")

- Source: the owner's profile view `ProfileView.Currency` (M13 Types.Player 116; `InventoryView.Coins` 83 = the same) sent by
  `PlayerDataSync` (M13 DataService `flushSyncs` 94-112). Every `DataService:Update` re-sends it (ProfileManager `_onChanged` 789-790).
  No player attribute or leaderstats holds coins.
- Lobby: LC `onProfile` 1008 (listened 2725) → `ProfileAdapter.fromView` (M13 ProfileAdapter 236, 249-252: `data.Coins` = Currency /
  Inventory.Coins) → `refreshScreens` → `lobbyBinder:SetCurrency(data.Coins, nil)` (LC 522, 2520). LOBBY `Screen.Currency.Coins.Counter`
  (18-19, `SetCurrency` 1680-1708): counts up/down over 0.6 s while the lobby shows; a gain flips the coin, throws a gold ring splash
  and floats "+N" (`floatGain`, 1699-1705); gems show 0.
- Match HUD: **no balance shown**. MatchHud's Store does keep `store.Profile` (PlayerDataSync) and `store.Reward` (RewardGranted
  `{ Xp, Currency, Lines, LeveledUp }`, M13 Types.Net 341-348; Bindings 196-200).
- When it changes: match end (ProgressionService → RewardGranted + sync); a quest completion mid-match (QuestService 474-478:
  DataService:Update → sync, plus `Notify "QuestComplete"` to everyone → QuestToast banner + FXController QuestBurst eruption);
  crates, purchases, admin `give`. **Not on a kill.**
- Hook: a HUD balance can read `store.Profile.Currency` and add the client-side coins earned this round (OnReward) for a live
  "pending" number; the real number only moves at match end or on quests.

## 4. Mode and clock

- Mode: `store.Match.ModeId` (ST 75; from `MatchStateChanged` + the `ModeId` match attribute, ST 485-488, 512-533).
- Names: MC (10-20) `ShortName` per mode: TurfWar "Turf", TeamDeathmatch **"TDM"**, CaptureTheFlag **"CTF"**, FreeForAll **"FFA"**,
  GunGame "Gun Game", Duel "Duel", Dummy (hidden); `DisplayName`, `AccentColor` (#ff4150 TDM, #2f5bff CTF, #f2e312 FFA …);
  `Icon = ""` for every mode (no mode icon art in code). The Gamemodes screen cards (matchmaking `gm/code/GamemodesModel.lua` 38-47)
  carry template art only. GS `_stepMode` 1444-1456 writes `ModeLabel` from `Catalog.modeName` + `goalText(modeId, ScoreLimit)`,
  but GHN hides ModeLabel on this layout (2340-2343).
- Rotation: RC 71-91: TidewaterPlaza + TestingMap host TeamDeathmatch (600 s, ScoreLimit 100, OvertimeMax 60) and CaptureTheFlag
  (600 s, 10, 60). Matchmaking playlists (10-20, reserved servers, not published) add Duels 1v1-4v4, Quick TDM/CTF 4v4, FFA 8.
- Clock: `GameplayScreen.remaining(store, serverNow)` (GS 1513-1534): `Rotation.RoundEndsAt` while `Rotation.Phase == "Round"`, else
  `MatchEndsAt`/`PhaseEndsAt` in Playing/FinalPhase, `MatchEndsAt` in Intro, 0 in Ended/Results. `Match.Overtime` (from
  MatchStateChanged) prefixes "+". TimerModel.format = m:ss rounded up (M13 TimerModel). Overtime: MM `_timeUp` 1569-1587 sets
  `Overtime` and Playing with no new end, so the clock most likely reads "+0:00" for the whole sudden death (cap 60 s) (unverified).
- Today's look: TRY `stepClock` 1009-1084: pill drops 120 px (outBack 0.45 s) with one icon turn; yellow ≤ 60 s, red #ff4b4b ≤ 10 s;
  x1.22 kick at 60 / 30 / 10…1 (not in overtime); last digit rolls up 0.2 s; red Flash + icon wobble in the last 10 s.

## 5. Team scores

- Data: `Store.Match.TeamScores[teamId]` from `MatchScoreUpdated` (ST `OnScores` 535-558; MM `_scorePayload` 3086-3113
  `{ MatchId, Hidden, Teams = {Id, Score}, Combatants = {Id, Score} }`), flushed at most every 0.1 s (MM `_flushScores` 3073-3084,
  MatchConfig `ScoreBroadcastInterval` 0.1). TDM: +1 team and +1 combatant score per credited splat (M13 TDM 209-216). CTF: +1 per
  capture (M13 CTF 247-248).
- Who scored: `OnScores` returns per-combatant gains; Bindings passes them to MH `_onEvent` as `extra` for MatchScoreUpdated, which
  ignores it today (MH 1938-1941). TDM also has the `CombatantEliminated` KillerId just before. CTF: `Notify` Kind "Banner"
  `{ Id = FlagTaken|FlagDropped|FlagReturned|FlagCaptured, Text ("FLAG CAPTURED!"…, CTF 91-96), ObjectiveId, TeamId, CombatantId,
  FlagTeamId }` (CTF 175-189) to everyone.
- Today's look (Trythis): TRY `stepScores` 1106-1204: pills slide in, a change counts up over 0.4 s, bumps x1.2 (0.32 s), Flash;
  a gain starts a Shine on that side's meter fill and bumps the Tick (1122-1125); the tug-of-war split springs to the new share.
  Leading!/LeadingR badge on the leader's side (TRY 26-29, `stepLead` from 1439).
- Old Points splat code: GHN `stepPoints` 1542-1661 (squash x1.14, 4 drops thrown, 8 spray droplets, number x1.38 ±4°, Leading! pill
  at 1627-1660) **is still in the module but never runs on Trythis**: the Trythis stage list (GHN 2346-2355) has no "points" stage,
  and the Trythis template has no `AllyPoints` / `EnemyPoints` (removed; spec pins them gone), so `_points` stays empty (1112-1117).
  Reusable only with frames of that shape (RimEdge/Rim/Body/Drop1-4, Score, Label) plus a stage added to the Trythis list.

## 6. Ranking for a top-10 list

- Live roster sort: KBM `before` 39-57: Kills ↓, Deaths ↑, Assists ↓, name (case-insensitive, then exact), Id. `KillBarModel.sort` 60-64.
- TAB leaderboard: M13 LeaderboardScreen `sections` 134-176 sorts by `MatchScore.better` (score ↓, kills ↓, deaths ↑, assists ↓,
  captures ↓, CombatantId ↑); score = Kill 100 + Assist 50 + Capture 300 − Death 25, floor 0 (MatchEndConfig `Score` 27-33). The
  viewer's team first; FFA = one list. Same order as the MVP / top-5 end show.
- Trythis roster: TRY `stepCards` 1210-…: per side, `store:Participants()` (Present, TeamId > 0; bots included, leavers dropped)
  → `KillBarModel.sort` → ranks 1-10 get a card (1237-1241); a card follows its player and springs to its rank slot (k 170, c 26,
  1296-1297); #1 next to the middle; viewer's Rank/Kills yellow; enemy HP real only 4 s after a hit (1319-1321). The viewer has no
  guaranteed card past rank 10 (only possible in teams > 10). Rows scale x1.4, down to x1.122 at 10 a side (`rosterScale`).
- Fields per entry: `Id, Name (store:Name), TeamId, Kills, Deaths, Assists, Alive, HP, MaxHP, AvatarUserId, UserId, Kind ("Player"/"Bot")`;
  mode score `Match.CombatantScores[id]`.
- Max players: rotation `MaxPlayers = 20` (10 v 10; TestingMap MinTeamSize 10, Tidewater 5 v 5 bots growing with humans) (RC 89-90);
  matchmaking playlists ≤ 8.

## 7. The ability row

**Where (template, from the GameplayHUDNew import grown x1.25 by template_v3 fix4)**: `Screen.Abilities` ≈ x 718.5-1173.5,
y 883.5-1021 (455 × 137.5). Slots 137.5 px: `AbilityX` (Special) centre (787, 952), `AbilityG` (Grenade/RPG) (946, 952), `AbilityZ`
(Ability 2, "SOON") (1105, 952). Each: `Base` (rotated -90 art), `Clip.Liquid` (CanvasGroup) > `Cooldown` + `Wave.Bump1-7`,
`Clip.Bubble1-3`, `Icon`, `Names.<Tier>.Bar/Text`, `Count`, `Key` (top-right). Abilities frame attributes `Icon_<itemId>` /
`IconDefault` give X/Z icons; G shows the 3D model (WeaponIcon). Touch: `TouchAbilities` (0.5, 0.79) (GHN 112).
**Binder**: GHN `bindAbility` 900-951, buttons 1167-1191, `stepAbilities` 2102-2227, `Refused` 2229-2238. (The old AbilityBar is
still bound and stepped with SpecialReady / SpecialCharge / SpecialLockedUntil, MH 920 / 2717-2738, but it looks for
`Ability<n>Btn` slots (M13 AbilityBar) that this template doesn't have.)
**Data**: X: `entry.SpecialId`, `entry.SpecialLockedUntil` (2124-2127), total = `SpecialConfig.Lock.UseSeconds` 10 (SRV16 SpecialConfig
32-35; spawn lock `Seconds` 5 starts the liquid at half). G: slot 3 item or SubWeaponId, `entry.GrenadeLockedUntil` (none for InkRPG),
total `SubWeaponConfig.GrenadeCooldown` 10 (SRV16 25; ink cost 50). Z: fixed "RainCloud", always SOON. Read every frame against
`frame.ServerNow`. The special's gauge (SpecialCharge) is not drawn: since 2026-10-08 every gauge fills when the lock ends
(SRV16 SpecialService 37), so SpecialReady flips true at the lock's end, for every combatant (record attribute).
**Detection**: a use = a lock starts while unlocked (2142-2144 set `ability.UseAt = now`; the 5 s spawn lock after a respawn
trips it too, so "use" and "respawn" look alike unless the lock length is checked); ready =
lock ends (`ability.ReadyAt = now`, 2145-2146); a refusal = client-side only: a click on a locked slot, or InputController
`SpecialPressed` / `SubWeaponPressed` while locked (hooks 1193-1211), or any Z press (1212-1216) → `RefusedAt` + error sound. No
server refusal reaches the HUD.
**Motion today**: liquid floods to its level in 0.18 s after a use then drains; wavy surface (1.3 px idle, +4.5 on use, +2.2 each
second); bubbles while > 12 %; Count = seconds left, stamps x1.35 each second; icon hidden while cooling, stamps back x1.3 when
ready; slot press 0.93 → 1.06 → 1 on use; refused: shake ±7 px 0.32 s + Count red; key and name dim while cooling; entrance poses
Ability1-3 (HM 71-75, Reland 92-95). The Trythis G key hint refills with the same cooldown (TRY 35-36).
**SpecialPrompt pill** (HC 19-21, `stepPrompt` 2028-2045): on a SpecialReady false → true edge of the viewer
(`state.SpecialReady` from MH 2712) → `Notify(specialText(key), now, SpecialHold 3.2, priority 2)` = "Special Ability! Press X"
("Special Ability Ready!" on touch; HC 1940-1942); cleared as soon as SpecialReady goes false (used). Centre (960, 432).

## 8. Announcements and call-outs

| Part | Trigger | Shows | Rect (design px) |
|---|---|---|---|
| `KillBanner` | viewer's KillFeats lines (MH 1902-1909) | in 0.36 s, holds `BannerHold` 1.55 s, dries; chain lines take over (HC 158, 170-180, `Banner` 1217) | x 708.8-1211.2, y 284.7-452.1 (killbanner_move 10-06) |
| `Callout` | time marks 60 / 30 s (TimerModel) or server OneMinuteLeft (MH 1993-1997); QUEST COMPLETE!; `TeamCallout` | lands, holds `CalloutHold` 2.6 s, drips 0.45 s; shares the banner slot and goes first | centre (957, 356.5), 666 × 91 |
| `TeamCallout` | CTF `Notify` Banner → `GameplayHUDNew.flagLine` (GHN 369-385, `FlagRest` 150-155) → "<Ink> Took Your Flag!" / "Took The Flag!" / "Captured The Flag!" / "Dropped The Flag!" / "Flag Returned!" (MH 2013-2023) | the team word in its ink over a blob, rest slides 70 px | in Callout |
| `SpecialPrompt` pill | special ready (7), plus toasts: `toastFor` (MH 1813-1832) GO! / 1 MINUTE LEFT! / OVERTIME! and Banner/Toast texts → `ShowCallout("Toast")` → `Notify` | `PromptHold` 2.4 s, one at a time, special cuts in | centre (960, 432) |
| `Countdown` | last 10 s, Live, not overtime | ring + number stamps each second, red from 3, burst at 0 | centre (945.5, 223.5), 175 × 175 |

- About other players today: CTF TeamCallout (flag actor's team), strip-feed event rows (teammate special ready "OKKO TIDAL SLAM
  READY", flag rows; MH `_stepFeedEvents` 1239-1257, 2000-2011 → GS `OnFeedEvent` 2632-2661), the kill feed itself. Nothing announces
  another player's streak or feats.
- QuestComplete `Notify` goes to everyone (UserId, CombatantId…): the owner gets the QuestToast banner + eruption; other deployed
  players see the coin eruption on that player's character within view distance (M13 FXController.QuestBurst 23-34). It is the
  only existing "something happened to another player" signal besides kills / flags / teammate specials.

## 9. Layout facts (1920 × 1080; template build scripts, not checked in Studio)

| Part | Rect | Notes |
|---|---|---|
| `Top` (Trythis) | x 372.5-1547.1, y 44.6-260.9 | TimerPill centre (966.3, 82.9) 206.5 × 68; AllyScore x 372.5-476.9 / EnemyScore x 1442.7-1547.1, y 131.4-172.7; Meter x 489.6-1430.8, y 133.9-168.1 (centre 960.2); Ally row x 477.3-957.0, Enemy x 961.9-1441.6, y 182.5-260.9 before RosterScale (x1.4 at 5 v 5 → Ally x 285-957, y 182-292) |
| `Leading` / `LeadingR` | centres (254.9, 164.9) / (1665.5, 164.9), 272.8 × 239.1, ±13° | LeadingR mirrors around x 960.2 |
| `Minimap` (round) | frame x 107.7-340.0, y 710.4-959.1; circle `MapScreen.MapClip` (CanvasGroup) centre (220.8, 841.8) Ø 224.6, `Outline` Ø 232.3 | `Pill`/`Keycap` on its top edge (x ≈ 169-279, y ≈ 710-747); attrs `MapStyle = "Round"`, `TouchPosition` (0.0591, 0.34), `TouchSize` (0.0932, 0.1774); player-centred, heading-up |
| `Player` (HP bar) | x 16.5-411.5, y 973.5-1018.5 (395 × 45) | Track/Trail/Fill native pills, Cur/Slash/Max |
| `KillFeed` (strip) | frame ≈ x 1508-1888 from y 177; rows absolute: right edge 1889.7, tops 217 + 38.4 × slot (+ `LeadInset` 52 while LeadingR shows), 33.6 tall, 5 rows × 8 s | SF 63-74, `rowTop` 263-265, placement 1203-1213 |
| `CoinFeed` | centre (945.6, 790), 257.3 × 70.1 (x 817-1074, y 755-825) | Line1 (top proto), Line2 (bottom = where new lines land) |
| `Version` | centre (945.1, 1055.5), 328 × 24 | "v<PlaceVersion> (BETA) • <country> • <ping>ms" (GHN 2292-2318) |
| `KeyBar` (Trythis) | x 1281.7-1883, caps y 1029-1060 | SettingsBtn K, BoardBtn TAB, GrenadeBtn G, LobbyBtn L; attrs PadShift / Fold |
| `GunSlots` (cards) | box x 1338-1891, y 882-1016 (553 × 134) | held card 144, idle 115, gap 20, right edge 1883, bottom 1016, row starts x 1469; WeaponName ends 8 px left of Slot1 (CARDS 66-75) |
| `Abilities` | x 718.5-1173.5, y 883.5-1021 | see 7 |
| Call-outs | see 8 | Countdown (858-1033 × 136-311) overlaps the Top bar's inner cards (unverified) |
| `Crosshair` / `IncomingShot` | 200 × 200 at the centre / centre (946, 472.5) 302 × 77 | |

- **Strip feed bottom-left, newest at the bottom: not without code changes.** SF places rows at absolute design coordinates
  (`StripFeed.Right` 1889.7, `StripFeed.Top` 217 are module constants) mapped into whatever rect KillFeed has
  (`position = ((cx - rect.X) / rect.W, …)`, SF 1209-1212), so moving the KillFeed frame does not move the rows; slot 0 (newest) is the
  top row and older rows go down (`rowTop`); rows are right-aligned (`cx = right - w/2`), wipe in from the right edge and exit 44 px to
  the right, and the strip's clear end and cut corner are drawn for a right anchor. Needed: anchor constants or attributes (left /
  bottom), a direction sign for the slot step, left alignment, mirrored wipe / exit / gradient.

## 10. Specs that pin these parts (local copies in `gameplay_hud_trythis/build/weapons/code/specs/`, 10-20)

- `Tests.Hud.GameplayHUDNew.spec` case 781: every Trythis path (Top.TimerPill.*, scores, Meter fills, Tick, Leading/LeadingR,
  Minimap.Outline / MapScreen.MapClip (CanvasGroup) / Ring / Reveal / Pill / Keycap, the four KeyBar caps, 20 cards × 13 parts,
  GunSlots cards, Abilities.AbilityX/G/Z, Player.Fill/Track, Countdown, Callout, SpecialPrompt, KillBanner, IncomingShot.Indicator,
  EnemyInkBorder, KillFeed, Crosshair, CoinFeed, Version); AllyPoints / EnemyPoints / Top.Score / Leading.Bg / old KeyBar rows
  absent; the Style attributes; 60 InkTint pictures; anchors 0.5. Case 865: map above the HP bar (< 20 px gap), Outline 232.3,
  MapClip 224.6, KeyBar right 1883, badges mirrored about 960.2, GunSlots 553 × 134 at (1338, 882), and GunSlots / Abilities /
  Player / Countdown / Callout / KillBanner where the parked template has them.
- `Tests.Hud.GameplayHUDCards.spec` (SlotStyle Cards, 144/115, right 545 / bottom 134); `Tests.Hud.StripFeed.spec` (right
  1889.7, tops 217 + 38.4, 5 rows × 8 s, LeadInset 52, newest on top); `Tests.Hud.HudCues.spec` (19 key caps incl. the Trythis
  KeyBar caps, Minimap.Keycap); `Tests.CrossPlatform.TouchLayout.spec` (HUD zones: Top, Minimap, KillFeed, KillBanner, Abilities,
  GunSlots, Countdown, Callout, SpecialPrompt, Crosshair); `SuperJump.Map.MapHint`, `Hud.MinimapRound`, `Hud.CrosshairRig`,
  `Hud.FeedModel`; V1-era `HudScreens` / `HudPolish` / `HudOverlays` use the parked template via `DevTools.HudV1Template`.
- MobileController finds `PlayerGui.GameplayHUDScreen.Screen.Minimap` by name; HudKeycaps names the caps; QuestToast `CoverParts`
  names parts it hides; MatchHud binds on `Layout = "GameplayHUDNew"`, Trythis on `Design = "Trythis"`.

## Unverified
- Everything above versus Studio (closed for the whole pass). Pushes after these dates are not seen: GHN/TRY/SF 10-19, CARDS 10-20,
  MH/GS 10-19, Store/HudCallouts/HudMotion/KillFeats pulled 10-19, MatchMachine/RotationConfig/ModeCatalog/Keys 10-20, M13 modules
  (KillRewards, ProgressionConfig, Rewards, FXController, Bindings, LeaderboardScreen, DataService, QuestService, modes) 10-13.
- All rects: derived from build scripts and import plans, not read from the live template (KillBanner and SpecialPrompt sizes come
  from older records; the Countdown/Top overlap is a computed guess).
- The overtime clock showing "+0:00" for the whole sudden death.
- Whether a quest completion mid-match visibly changes anything on the match HUD besides the QuestToast banner.
- How the Trythis roster sides behave in FFA (TeamId per player) and matchmaking servers (not published).
