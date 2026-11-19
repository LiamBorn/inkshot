# INKWAVE weekly quests: plan

Status: **being built (2026-10-10).** The user said "execute this plan", so every §12 decision is the
recommendation, except two the user gave the UI tweening session, which is making the TAB board live: **TAB is
keyboard only** (no gamepad or touch button for now) and the board shows **only in rounds** (deployed, HUD
allowed), not in the lobby. The board and its screen belong to that session; this build fills the Quests panel.
Interfaces: [CONTRACT.md](CONTRACT.md). Helper rules: [AGENT_RULES.md](AGENT_RULES.md). What changed:
[CHANGES.md](CHANGES.md).

Sources:
- your Figma frames on the Gameplay HUD page, next to the Teleporting frame (screenshots in `figma/`):
  - **Quests** `671:229` (300 × 472);
  - **Leaderboard** `671:230` (900 × 700);
  - the reference screenshot `670:147`: another Roblox shooter's TAB board with a quest card on its left.
- a read-only survey of the local script mirror `reference/weapon_showroom/code/mirror` (957 scripts,
  2026-10-08), plus the later CHANGES.md notes (admin panel, match end, coin assist, UI preload). Studio had no place
  open today. **Re-check every script against the live place before editing it.**

---

## 1. In short

- **3 quests per player per week:** one Easy, one Medium, one Hard. They're drawn at random, per player, from a
  pool of about 90 quests (§4.2). Two players in the same server usually have different quests.
- **Weekly reset:** every Monday at 00:00 UTC (Sunday 8 PM Eastern, 5 PM Pacific). Unfinished quests vanish and
  3 new ones are drawn. The panel shows the time left ("6D 23H 59M  Till reset").
- **Progress counts on the server** during rounds, from things the server already knows: splats, assists, head
  hits, flags, wins, rounds played, specials, Super Jumps. The client never reports progress, so there's nothing to
  spoof, and the feature needs **no new client→server remote**.
- **Finishing a quest pays at once.** A fountain of coins (or the reward's own art) erupts from the player's
  character, rains down around them with gold splats, then pours back into them while a "QUEST COMPLETE!" call-out
  shows the quest and "+500 Coins". Players nearby see the eruption too (§5).
- **Where:** hold TAB. The leaderboard opens with your Quests panel on its left, as in your frame. M keeps the map
  (§6.3).

---

## 2. Your frames and the reference

![Quests](figma/quests_671-229.png) ![Leaderboard](figma/leaderboard_671-230.png)

**Quests** (`671:229`, 300 × 472):
- `Title` "QUESTS!" and a subtitle "Pick a landing spot". The subtitle came over from the Teleporting frame;
  §12 Q10 asks what it should say.
- 3 rows, all named `Stat5` (90 px tall, 95 px apart). Each row has:
  - `Band`, the row's backing;
  - `Label`, the quest text (177 × 55, two lines);
  - `HealthBar` (180 × 20) with `Fill` and a `Label` "5/20";
  - `#sunburst67_image`, `Icon` (the gold splat coin, 66 × 66) and a `Label` "500 Coins".
- Footer `Title`: "7D 23H 59S" / "Till reset". I read "59S" as minutes ("7D 23H 59M"); under an hour it would
  switch to "59M 59S".

**Leaderboard** (`671:230`, 900 × 700):
- `Shine` (the striped panel) and `Group 414` > `ModeBar`, the header pill "Leaderboard TAB".
- The body is empty: no header row, no player rows yet.

**Layout:** Quests sits 30 px left of the leaderboard and is centred on it vertically. Together they are
1230 × 700 design px, which fits a 1920 × 1080 screen with room to spare.

**The reference** (`670:147`) shows what the full board could hold: a header row (Player, Damage, Kills, Deaths,
Assists, Input), one row per player with a rank badge, and the quest card on the left. Two of its quests ("kills
with a picked-up enemy weapon", "backstab kills with a melee weapon") need systems INKWAVE doesn't have (weapon
pickups; Quick Melee is designed but hidden), so the pool below sticks to what INKWAVE can count.

---

## 3. What the game has today

From the mirror survey (2026-10-08) plus the later notes.

**Saved profile** (`Services.DataService`, the only writer):
- One DataStore, `InkwaveProfiles` (Studio: `InkwaveProfiles_Studio`), session-locked, autosaved every 60 s. The
  `Data/SingleStore` spec forbids a second store, so quest data goes **inside the profile**.
- The schema is strict: `ProfileSchema.KNOWN_FIELDS` lists every field, and `validate` rejects unknown ones, so a
  `Quests` field must be added to the type, KNOWN_FIELDS, `new`, `reconcile`, `validate` and `toView`.
- Versions only move forward through `Migrations.Steps[n]` (pure, additive, a fixture and a spec each). The
  mirror is at v4. The weapon showroom made it **v5** on 2026-10-08 (Receipts, GiftTokens, WeaponKills), so quests
  would be **v6**. Check the live `CurrentVersion` first.
- Writes go through `DataService:Update(player, mutator)`. After every Update the client gets the whole profile view
  (`PlayerDataSync`, batched per frame). That's how the lobby learns its coin balance today.

**Currency:**
- Coins are the profile's `Currency` (0 to 1e9). **Coins are the only real currency.** Gems are a placeholder in
  the lobby, loadout and shop bars: always 0, and their "+" buttons say "soon".
- Coins are paid at the round end (`ProgressionService:GrantMatchRewards` → `Rewards.compute`, one
  `DataService:Update`). `RecentMatchIds` stops a round paying twice.
- `RewardPolicy` skips bots, custom and test matches, and NoRewards rounds (an admin `endround`).
- Outside a round, only the admin `give` command (2026-10-09) adds coins, with a `DataService:Update` floored and
  clamped to `CurrencyMax`. Quest payouts do the same.

**What the server already counts or announces** (all usable from a new QuestService):

| Source | What it gives |
|---|---|
| `DamageService.Eliminated` | every splat: VictimId, KillerId, AssistIds, WeaponId, SubWeaponId, SpecialId, Headshot |
| `DamageService.Damaged` | every hit, with the damage actually done |
| `SpecialService.Activated` | a special used |
| `SuperJumpService.Landed` | a Super Jump landed |
| `ObjectiveService.ObjectiveEvent` | flag taken / dropped / returned / captured |
| `MatchService` `MatchStarted` / `PhaseChanged` / `MatchEnded` / `ParticipantLeft` | the round's life, and the result rows: Score, Kills, Deaths, Assists, TurfPoints, Headshots, Dominations, Medals (MVP…), PlayedSeconds, Left; plus MatchId, ModeId, MapId, Winner, Source |
| `CharacterService:GetCombatant(...)` | `Kind` "Player" or "Bot" |

Not counted anywhere today: squid swim distance, jump pad launches, double splats and revenge splats on the server
(the HUD works the feats out on the client).

**Leaderboard:** none. TAB holds the stage map (`InputConfig`: "Tab still holds the map until a Scoreboard action
takes it"). The HUD's "Leaderboard TAB" is a hint only. `Top.Roster` is the top-10 kill bar. The ranked ladder
exists but is idle and unreachable.

**What a leaderboard can read:** every combatant's replicated record (`ReplicatedStorage.Combatants.<id>`) already
carries DisplayName, AvatarUserId, Kind, TeamId, Alive and this round's **Kills, Deaths, Assists and TurfPoints**.
The board needs no new server data, except a player's device (§12 Q15).

**Screens:** 17 registered screens (`Keys.UiScreens`), pinned by `UiScreens.spec`, `UIKit/Contracts.spec` and
`UiTemplatesLive.spec`. A new screen needs a Keys entry, a `ScreenPolicy` rule and a binder.

**Coin VFX:** `FXController.CoinDrop`:
- the splat coins: arcs out of the victim, gold ground splats, a magnet into your character;
- it works at any position, so it can spawn coins at your own chest and steer them home to any point;
- the mirror's copy caps a spawn at 12 pieces and 48 live coins. The live copy is newer (2026-10-08: 0.5 coins per
  piece, ground splats, the higher "bonus" fountain).
- In the lobby you're a display puppet (`LobbyView`), not a live character, so coins must be aimed at the puppet.

**Time:** no daily or weekly logic exists. The ranked seasons use fixed unix times and an injectable clock, which
is the pattern to copy. Seeded randomness: `Random.new(seed)` plus `PaintMath.HashCombine` /
`ShotMath.MixSeed`.

**Messages to the client:** `Notify { Kind, Text?, Data? }`. Clients ignore kinds they don't know, so a
"QuestComplete" kind is safe to add.

---

## 4. The quests

### 4.1 What a quest is

A quest is a **template** plus a **tier**. A template says what is counted and how the text reads; the tier sets
the target and the reward.

```lua
-- Shared.Config.QuestCatalog (one entry per template)
SplatsWith = {
	Category = "Weapon",                  -- the 3 quests of a week never share a category
	Counter = "Splat",                    -- the event it counts (§4.4)
	Filter = { Weapon = "$weapon" },      -- "$weapon" = one weapon the player owns, chosen at the draw
	Text = "Splat {n} enemies with the {weapon}",
	Targets = { Easy = 10, Medium = 25, Hard = 50 },  -- a tier left out = never drawn at that tier
	Weight = 3,                           -- how often it's drawn compared with others
	Scope = "Week",                       -- "Week" adds up all week; "Round" must happen in one round
},
```

Rewards are per tier (`QuestConfig.Rewards`), so a template never names a reward unless it overrides one:

| Tier | Reward | Why |
|---|---|---|
| Easy | 250 coins | about one round's pay (a win pays ~200–500, a loss ~100–300) |
| Medium | 500 coins | your frame's number |
| Hard | 1,000 coins | a week of all three = 1,750 coins, a bit more than a Burst Rifle (1,500) |

A reward is `{ Kind, Amount }`. `Kind` is `"Coins"` today. `"Gems"`, `"Xp"` and chests plug in later through
the same table and the burst's art table (§5.3); see §12 Q3.

### 4.2 The pool

27 templates. With their tiers and weapon variants they make **about 90 different quests**. Adding a quest is
one table entry; nothing else changes.

"Source" says where the count comes from (§3). Counters marked **new** need a few lines of new counting code (§7),
because nothing counts them per player on the server today.

| # | Text | Category | Source | Easy | Med | Hard | Notes |
|---|---|---|---|---|---|---|---|
| 1 | Splat {n} enemies | Splats | Eliminated | 15 | 40 | 80 | |
| 2 | Splat {n} enemies with the {weapon} | Weapon | Eliminated + WeaponId | 10 | 25 | 50 | one variant per gun the player owns (AK, Burst Rifle, Shotgun, Sniper, Pistol, RPG) |
| 3 | Get {n} head-hit splats | Splats | Eliminated + Headshot | 5 | 15 | 30 | |
| 4 | Get {n} head-hit splats with the {weapon} | Weapon | Eliminated + WeaponId + Headshot | – | 5 | 12 | per owned gun, like 2 |
| 5 | Splat {n} enemies with grenades | Weapon | Eliminated + SubWeaponId | – | 5 | 12 | |
| 6 | Splat {n} enemies in one round | Splats | Eliminated, Scope Round | – | 10 | 20 | the bar shows the best round so far |
| 7 | Go Dominating {n} times | Splats | Eliminated + KillRewards' streak rule | – | 2 | 5 | |
| 8 | Get {n} double splats | Splats | **new**: 2 splats within the kill banner's window | – | 3 | 8 | the window moves to shared config, so the HUD and the server agree |
| 9 | Get revenge {n} times | Splats | **new**: splat the last enemy who splatted you | 3 | 8 | – | |
| 10 | Splat {n} enemies from 40+ studs away | Weapon | **new**: killer and victim positions at the splat | – | 5 | 15 | |
| 11 | Deal {n} damage | Splats | Damaged | 2,500 | 7,500 | 15,000 | |
| 12 | Get {n} assists | Teamwork | Eliminated + AssistIds | 8 | 20 | 40 | |
| 13 | Super Jump to a teammate {n} times | Teamwork | SuperJumpService.Landed | 3 | 8 | – | wording: §12 Q11 |
| 14 | Use your special {n} times | Teamwork | SpecialService.Activated | 5 | 15 | 30 | |
| 15 | Capture {n} flags | Objective | ObjectiveEvent FlagCaptured | – | 2 | 5 | only while CTF is in the rotation |
| 16 | Win {n} Capture the Flag rounds | Objective | MatchEnded + ModeId | 1 | 3 | – | only while CTF is in the rotation |
| 17 | Win {n} Team Deathmatch rounds | Objective | MatchEnded + ModeId | 1 | 3 | – | only while TDM is in the rotation |
| 18 | Ink {n}p of turf | Paint | result row TurfPoints | 1,000 | 3,000 | 6,000 | tune the numbers after a playtest |
| 19 | Play {n} rounds | Match | MatchEnded | 2 | 5 | 10 | the "played" rule in §4.4 |
| 20 | Win {n} rounds | Match | MatchEnded + Winner | 1 | 3 | 6 | |
| 21 | Finish in the top 5 {n} times | Match | the match-end Showcase | – | 2 | 5 | |
| 22 | Be the MVP | Match | the MVP medal | – | – | 1 | |
| 23 | Score {n} points in one round | Match | result row Score, Scope Round | – | 1,500 | 3,000 | 100 a splat, 50 an assist, 300 a flag, −25 a death |
| 24 | Splat more than you're splatted in {n} rounds | Match | result row Kills > Deaths | – | 3 | 6 | |
| 25 | Earn {n} coins from rounds | Match | the round payout | 500 | 1,500 | 3,000 | kill bonuses count; quest rewards don't |
| 26 | Bounce off a jump pad {n} times | Movement | **new**: a signal where the pads launch | 10 | 25 | – | only while a map with pads is in the rotation |
| 27 | Swim {n} studs as a squid | Movement | **new**: server-side distance while in a squid swim state | 1,000 | 3,000 | – | optional, built last |

The texts avoid "Turf War", "inkling" and the other Splatoon terms the 2026-10-09 IP review flagged. "Super
Jump" is already on screen in the game today; quest 13 follows whatever §12 Q11 decides.

### 4.3 The weekly draw

When a player's profile loads in a new week (or the week turns while they're online), QuestService draws their 3
quests:

1. **Slots:** slot 1 is Easy, slot 2 Medium, slot 3 Hard. The panel shows them in that order.
2. **Eligible templates** for each tier: the template has a target for that tier, and its requirements hold now:
   - weapon quests only use weapons the player **owns** (new players own the AK, Pistol and grenade);
   - mode and map quests only appear while that mode or map is in `RotationConfig`.
3. **No two quests share a category** (no "Splat 40" next to "Splat 25 with the AK").
4. **Not last week's templates**, when the pool allows it (the profile keeps last week's 3 template ids).
5. **Weighted pick** with `Random.new(seed)`, seed = hash(UserId, week number, `QuestConfig.Salt`). The same
   player in the same week always gets the same draw, which makes tests and support questions easy. Changing
   `Salt` reshuffles everyone's next draw.
6. The result is **stored** in the profile with its target, reward and text. Editing the catalog mid-week never
   changes a quest someone is already working on.

If a stored quest becomes impossible (its mode left the rotation), the next profile load replaces just that slot
with a fresh quest of the same tier.

**Week number:** `floor((serverUnix − 345600) / 604800)`. 345600 s is Monday 1970-01-05 00:00 UTC, the first
Monday after the Unix epoch. A config offset (`ResetOffsetHours`) moves the reset if you pick another time.
Server time only: the client's clock never decides anything.

### 4.4 What counts

- **Only real players** have quests. Bots never get any.
- **Only live rounds:** phases Playing and FinalPhase (overtime included), and only while the player is deployed
  in the round. Not the lobby practice, not the Dummy mode, not the round-end show.
- **The payout's rules apply** (`RewardPolicy`): custom matches, test matches and NoRewards rounds count for
  nothing, so friends can't farm each other in a private room (§12 Q6).
- **Bot victims count** (the rotation is mostly bots today). One config switch turns that off once servers fill
  with players (§12 Q5).
- **"Played a round"** (rounds played, wins, top 5, MVP, positive rounds) needs the player to be deployed when the
  round ends **and** to have been in it for at least 2 minutes (`QuestConfig.MinRoundSeconds`, a fifth of a
  10-minute round; the result row's `PlayedSeconds`). Joining in the last 10 seconds of a winning round doesn't
  count as a win.
- **Live counts and round-end counts.** Splats, assists, damage, specials, Super Jumps and flags count the moment
  they happen. Turf, wins, rounds played, top 5, MVP and score are added when the round ends, or, for someone who
  leaves early, from their row so far when they leave.
- **Round-scoped quests** (6 and 23) keep the best single round. Their bar shows the best round so far, e.g.
  "12/20".
- **Splats** are credited the way the kill feed credits them (the killer of record). A splat by a grenade counts
  as a grenade splat, not as a splat with the main weapon.
- Progress stops at the target. Extra splats after a quest is done count for nothing.

### 4.5 When does the reward arrive

At the moment the quest completes, not at the round end:
- the server adds the coins to `Currency` (floored, clamped to `CurrencyMax`, as the admin `give` does) and marks
  the slot paid **in the same `DataService:Update`**, then asks for a save. A quest pays exactly once, even if two
  events finish it in the same frame. If the server dies before the save, the coins and the "paid" mark are lost
  together, so the quest simply completes again later: never paid twice, never lost;
- it sends a `Notify { Kind = "QuestComplete" }` to every client. The owner gets the call-out and the coins; the
  others draw the eruption on that player's character if it's in view.

---

## 5. Completing a quest: the eruption

### 5.1 What the player sees

1. **Pop** (0 s): a soft white flash and a ring of gold splash at the player's chest. The CoinPickup sound,
   pitched up, plus the coin flare.
2. **Fountain** (0–0.6 s): about 50 coins shoot up and out in a tall cone, all directions, in three quick waves.
   It's the splat coin drop (`FXController.CoinDrop`) run as its own copy: bigger, aimed up, with the higher
   "bonus" fountain's launch and flare.
3. **Rain** (0.6–1.6 s): the coins fall around the player within about 8 studs, bounce once and leave gold splats on
   the ground, as splat coins do now.
4. **Pour back** (1.6–2.6 s): every coin lifts and streams into the player, quickest first. Each one ticks the
   pickup sound (at most 12 per second, pitch rising), and the call-out's "+500" counts up with them.
5. **Call-out** (0–3 s): "QUEST COMPLETE!" with the quest text and "+500 Coins", in the HUD's existing call-out
   slot under the top bar (the one "1 MINUTE LEFT!" uses). §12 Q12 asks whether you want your own Figma banner.

**How many coins:** `Amount / 10` pieces, kept between 24 and 60 (250 → 25, 500 → 50, 1,000 → 60). The number
on screen is always the real amount; the pieces are only the look, as with splat coins today.

### 5.2 Who sees it, and when

- **Everyone in the round** sees the eruption on that player's character (§12 Q4). For other players the coins
  pour back into the owner, never into them, and they don't hear the pickup ticks, only the pop.
- **The owner, alive in a round:** it plays at once.
- **The owner, splatted:** it waits for the respawn and plays when the character is back.
- **During the round-end show:** it waits until the show is over.
- **In the lobby:** you're the lobby's display puppet there (`LobbyView`), not a live character. The eruption
  plays from the puppet once the main lobby screen is showing (it waits while the shop, loadouts or showroom are
  open), and the coins pour into the puppet. The lobby's coin counter holds the old number and counts up as they
  land. Today it would jump as soon as the profile changes.
- **Several at once:** they play one after another, 1.2 s apart, smallest reward first.

### 5.3 Other rewards

The eruption reads a small art table, so other rewards are a row each:

| Kind | Pieces | Art |
|---|---|---|
| Coins | the splat coin (InkCoin + glow + flare) | exists |
| Gems | a gem sprite, same motion | needs art (§12 Q3) |
| XP | blue sparks into the player | can reuse the XP strip's colours |
| Chest | one chest pops out and bursts open | needs chests to exist (the shop's NORMAL CHEST is "soon") |

**Performance:** at most 60 pieces per eruption and at most 2 eruptions on screen at once (others queue). The
eruption has its own CoinDrop copy with its own limits, so it never eats the splat coins' budget (12 a spawn and
48 live in the mirror). Its particles go through FXController's per-frame particle slots like every effect.

---

## 6. The TAB panel

### 6.1 Leaderboard

The leaderboard is new: today "Leaderboard TAB" on the HUD is only a hint, and TAB holds the stage map
(`InputConfig` already says "Tab still holds the map until a Scoreboard action takes it").

Proposed rows, following the reference (your design decides the look):
- header: Player · Score · Splats · Deaths · Assists;
- team modes: two blocks in the team inks, the leading team on top; FFA: one list;
- each row: rank, the player's headshot, name and the numbers;
- your own row is highlighted; bots are listed like players, as in the kill bar;
- sorted by match score (the match end's `MatchScore` formula), so the order matches the MVP and top 5.

All of this comes from the combatant records the client already has (§3), so the board is client-only. Two things
are missing:
- **Flags** for the score in Capture the Flag: the records don't carry a player's captures. MatchMachine adds a
  `Flags` attribute next to Kills / Deaths / Assists.
- **Device** (the reference's "Input" column): only each player's own client knows it, so showing it means a
  small client→server report. §12 Q15 recommends leaving it out of v1.

In the lobby (between rounds or before deploying), TAB shows the round that's running, with the same Quests panel.

### 6.2 Quests panel

| Part | Shows |
|---|---|
| Title | "QUESTS!" |
| Subtitle | §12 Q10 |
| Row text | the quest text, two lines at most (texts are kept under ~45 characters) |
| Bar | `Fill` width = progress / target, springs to a new value; label "12/40" with thousands commas |
| Reward | icon by reward kind + "500 Coins" |
| Done | bar full and lime, a check stamp over the reward, the row's band dims, label "Done!" |
| Footer | "6D 23H 59M" (over an hour) or "59M 59S", then "Till reset" |

When progress changes while the panel is open, the row's bar springs forward and the row pulses once. When the
week turns while it's open, the rows flip over to the new quests.

### 6.3 Keys

| Device | Leaderboard + quests | Stage map |
|---|---|---|
| Keyboard | hold **TAB** | hold **M** (TAB is taken off the map) |
| Gamepad | hold **D-pad down** (free while the map is closed; Slot 1–3 use left/up/right) | hold VIEW, as today |
| Touch | a small leaderboard button next to MAP; tap to open, tap to close | MAP button, as today |

Follow-ups this causes:
- the HUD's "Leaderboard TAB" hint becomes true; its pad cap changes from VIEW to the D-pad glyph;
- the stage map's key bar says "[M] Release" instead of "[TAB] Release";
- the map and the leaderboard can't be open together: opening one closes the other.

### 6.4 Figma notes and what the code reads

Before the import:
- **Rename** the repeated names (the importer can do it, but names in Figma survive re-imports):
  - Quests: `Title` → `Title`, `Subtitle`, `ResetTimer`; the rows `Stat5` → `Quest1`, `Quest2`, `Quest3`;
    in each row `Label` → `Description`, `HealthBar` → `ProgressBar` (keep `Fill`, its `Label` → `Count`),
    reward `Label` → `RewardLabel`, `Icon` → `RewardIcon`;
  - Leaderboard: the inner frame is also called "Quests"; rename it `Board`.
  - Never name a layer "Name".
- **Add a done look** to one row (or tell me to build it in code): the check stamp and the dimmed band.
- **The leaderboard rows:** one header row and one player row are enough. The code clones the row per player. A
  second row style for "you" helps, as does a team header.
- **Touch:** a leaderboard button for phones, next to MAP (or I reuse the MAP button's art with a new icon).
- **Live text:** keep every text a live text layer. Test with a long quest text ("Splat 50 enemies with the Burst
  Rifle") and a long name (20 characters).

Parts the code reads (one ScreenGui, `LeaderboardScreen`):
- `Screen.Board`: `ModeBar` (header pill), `Header`, `Rows` > `Row` (template), optional `YouRow`, `TeamHeader`;
- `Screen.Quests`: `Title`, `Subtitle`, `ResetTimer`, `Quest1`–`Quest3` > {`Band`, `Description`,
  `ProgressBar` > {`Fill`, `Count`}, `RewardIcon`, `RewardLabel`, optional `Done`}.

---

## 7. Code changes

New modules are marked **new**. Everything else is an edit to an existing script, re-checked against the live place
first.

**Shared (pure code, unit-tested without a server):**

| Module | Change |
|---|---|
| `Shared.Config.QuestConfig` **new** | slots (3), tiers and rewards, `ResetOffsetHours` (0 = Monday 00:00 UTC), `Salt`, `MinRoundSeconds` (120), `CountBotVictims` (true), `LongShotStuds` (40), the double-splat window, the eruption's numbers (pieces per coin 0.1, min 24, max 60, gap 1.2 s, 2 at once) |
| `Shared.Config.QuestCatalog` **new** | the 27 templates (§4.2) |
| `Shared.Quests.QuestWeek` **new** | `weekOf(unix)`, `startsAt(week)`, `resetsAt(week)`, `timeLeftText(seconds)` ("6D 23H 59M" / "59M 59S") |
| `Shared.Quests.QuestDraw` **new** | `draw(userId, week, context)` → 3 slots (§4.3); `validateCatalog()` |
| `Shared.Quests.QuestMatch` **new** | how much an event adds to a slot (filters, scope), and a slot's text |
| `Shared.Types.Player` | `ProfileView.Quests`: week, reset time, and per slot the text, target, progress, reward and done |
| `Shared.Types.Net` | the `QuestComplete` Notify data: UserId, CombatantId, slot, text, reward |

**Server:**

| Module | Change |
|---|---|
| `DataService.ProfileSchema` | `Quests` in the type, `KNOWN_FIELDS`, `new`, `reconcile`, `validate` (§8) and `toView` |
| `DataService.Migrations` | step v5 → v6: adds an empty `Quests` (pure, no config, per the file's rule) + fixture `ProfileV6` |
| `Services.QuestService` **new** | auto-discovered like every service. On `ProfileLoaded`: draw if it's a new week, swap out impossible quests. A timer to the next reset (plus a 60 s safety tick) redraws for everyone online. Subscribes to the events in §3. Writes each counted event at once (splats are a few a minute), except damage, which is summed and written every 2 s. **On completion**, in the same write: pays, marks paid, then requests a save and sends `QuestComplete` |
| the jump pad code (`MovementValidator.GrantLaunch`) | fires a `Launched` signal (quest 26) |
| `MatchService.MatchMachine` | a `Flags` attribute on the records in CTF (for the board's score) |
| `AdminService.Commands` | `quests <player>` (show), `quest <player> <slot> set/complete/reroll`, `questweek <player> next` (for testing a reset); same pattern and guards as the other 34 commands |
| server `DevBridge` | Studio-only helpers for specs and previews |

No new client→server remote. QuestService answers nobody; it only listens to server events.

**Client:**

| Module | Change |
|---|---|
| `Keys.UiScreens`, `UiScreens.ScreenPolicy` | `LeaderboardScreen`, Overlay layer, above the HUD and below pop-ups |
| `Controllers.LeaderboardController` **new** | owns TAB / D-pad down / the touch button, in rounds and in the lobby. Builds the board from the combatant records, binds the Quests panel to the profile view, and closes the map when it opens. A new controller, because MatchHud only runs in rounds and LobbyController is at 199 of Luau's 200 top-level locals |
| `InputConfig` | a `Scoreboard` hold action (Tab, D-pad down); Map loses Tab |
| `MatchHud.KeyHints`, `GameplayScreen` | the Scoreboard hint shows D-pad down on a pad; the "Leaderboard TAB" hint stays |
| the stage map's key bar | "[M] Release" |
| `FXController` + `FXController.QuestBurst` **new** | a public `QuestBurst(data)`; its own CoinDrop copy (eruption launch, pour-back to a moving target); the queue: alive → now, splatted → after the respawn, round-end show → after it, lobby → the puppet |
| `MatchHud.Screens.HudCallouts` | a QuestComplete call-out: title, quest text, "+500 Coins" counting up with the coins |
| `LobbyController.ProfileAdapter` | holds the coin counter at the old number until the eruption lands (new state goes in a table: the local limit) |
| touch HUD | the leaderboard button next to MAP |

---

## 8. Saved data

One new profile field, schema v6. About 600 bytes per player.

```lua
Quests = {
	Week = 2961,                 -- the week these quests belong to (2961 = Mon 2026-10-05 → Mon 2026-10-12)
	Slots = {                    -- exactly 3: Easy, Medium, Hard
		{
			Template = "SplatsWith",
			Tier = "Medium",
			Variant = { Weapon = "InkPistol" },      -- what the draw filled in
			Text = "Splat 25 enemies with the Pistol",
			Target = 25,
			Progress = 7,                           -- Round-scoped quests: the best round so far
			Reward = { Kind = "Coins", Amount = 500 },
			DoneAt = 0,                             -- unix time it was finished, 0 = not yet
			Paid = false,                           -- true once the reward is in Currency
		},
		-- two more
	},
	LastWeek = { "Assists", "Splats", "Wins" },     -- last week's templates, avoided by the next draw
}
```

`validate` checks:
- at most 3 slots;
- whole numbers, `Target` ≥ 1, `Progress` 0..`Target`;
- `Amount` 0..`CurrencyMax`;
- `Kind` is a known reward kind;
- `Text` up to 80 characters.

The client's view drops `Template`, `Variant` and `LastWeek`, and adds `ResetsAt`.

The v5 → v6 step only adds `Quests = { Week = 0, Slots = {}, LastWeek = {} }`. The real draw happens in
QuestService on load, because migration steps must not read tunable config.

---

## 9. Tests

New specs (`ServerStorage.Tests.Quests.*`):
- **QuestWeek:** the turn at Monday 00:00 UTC (one second before / after), `resetsAt`, the offset, and the
  countdown text at 7 days, 1 hour, 59 seconds and 0.
- **QuestDraw:**
  - the same seed gives the same draw;
  - one quest per tier, no shared category, owned guns only, rotation modes and maps only;
  - last week avoided, with a fallback when the pool is too small;
  - catalog check: every text fits (under ~45 characters once filled in), targets are above 0, sources are known,
    and a brand-new player can always get a full draw.
- **QuestMatch:** each source adds the right amount; weapon and mode filters; round scope keeps the best round.
- **QuestService**, using `Data.Support`'s fake players, fake clock and mock store:
  - a new week draws, the same week keeps its quests, and a reset while online redraws;
  - **a completion pays exactly once**, including two finishing events in one frame;
  - bots, custom matches and NoRewards rounds are skipped, and `MinRoundSeconds` is enforced;
  - a leaver's round-end stats are counted;
  - an impossible quest is swapped.
- **QuestBurst:** piece counts at 250 / 500 / 1,000; the queue rules; the eruption never touches the splat coins'
  limits; the `AudioFX/Quality` texture rules.
- **LeaderboardScreen:**
  - the template binds, with 3 quest rows, the done look and the countdown;
  - one row per combatant, team blocks, score order;
  - TAB closes the map and the map closes TAB.
- **Quests.Integration.QuestLive** (play mode): a credited splat in a live round moves a quest, and a completion pays
  coins to the Studio profile.

Specs that change because their numbers move:
- `Data/Migrations.spec`, `Data/ProfileSchema.spec`, `Data/Integration/DataFlow.spec`: schema 5 → 6;
- `UiScreens.spec`, `UIKit/Contracts.spec`, `UiTemplatesLive.spec`: 17 → 18 screens;
- the InputConfig specs (Glyphs, Coverage), `HudScreens` (hints) and `MapHint` (key bar text).

Specs that must **not** change: `RemoteFuzz`, the RequestSchemas count, `Core/Contracts` and `NoClientDamage`,
because there's no new client→server remote. If Q9 (reroll) or Q15 (device) is picked, each adds one remote with a
rate limit, a validator, a RemoteFuzz template, and an update to those counts.

---

## 10. Edge cases

- **The week turns during a round.** Events after the turn count toward the new quests. The old, unfinished
  ones are gone. An open panel flips to the new quests.
- **A quest completes in the last second of a round.** It pays at once; the eruption waits for the show to end and
  plays in the lobby, from your lobby avatar.
- **Leaving mid-round.** Progress so far is kept; it's in the profile, which is saved on leave. The round-end
  stats come from the leaver's row (`ParticipantLeft`), and must be written before DataService's leave save. At
  most the last 2 s of damage can be lost.
- **Joining another server mid-week.** Same quests: they're in the profile, and the profile's session lock keeps
  one server writing at a time.
- **One splat finishes two quests** (e.g. "Splat 15" and "10 with the Pistol"). Both pay, two eruptions play one
  after the other, two call-outs.
- **The catalog changes mid-week.** Stored quests keep their target, reward and text. A removed template's quest
  stays until the reset.
- **A quest becomes impossible** (its mode left the rotation). Replaced at the next load with a fresh quest of the
  same tier.
- **Bought a new gun mid-week.** It joins next week's draw.
- **Studio.** Studio playtests use the Studio profile store (`InkwaveProfiles_Studio`); live profiles are never
  touched.
- **Time.** Only the server's clock counts. The countdown is computed from the server's reset time, so a wrong
  clock on a player's computer can't move it.
- **Exploits.** The client sends nothing about quests. Splats on bots in a custom lobby don't count. The worst a
  cheater can do is play rounds.

---

## 11. Build order (after your word)

| Step | What | Needs |
|---|---|---|
| M0 | Figma: finish the leaderboard rows, the renames, the done look, the subtitle (§6.4) | you |
| M1 | Rules: `QuestConfig`, `QuestCatalog`, `QuestWeek`, `QuestDraw`, `QuestMatch` + their specs (pure code) | – |
| M2 | Server: QuestService (profile slice, draw, counting, payout, messages), the new counters, admin commands | M1 |
| M3 | Eruption: CoinDrop's quest burst (in rounds and from the lobby avatar), the call-out, the queue | M1 |
| M4 | TAB screen: import, binder, keys (TAB / D-pad down / touch button), map key changes | M0, M2 |
| M5 | Full suite, playtest, CHANGES.md with checksums and rollback | all |

M2, M3 and M4 touch different scripts, so they can run in parallel, as the admin panel and match end did.

---

## 12. Decisions

Each has a recommendation. "Go with your recommendations" answers all of them.

| # | Question | Recommended | Other options |
|---|---|---|---|
| Q1 | Reset time | Monday 00:00 UTC (Sunday 8 PM Eastern) | another day or hour |
| Q2 | Rewards per tier | Easy 250 / Medium 500 / Hard 1,000 coins | 500 for all three, as in the frame |
| Q3 | Gems | coins only for now. Gems are a placeholder today (always 0); when they become real, quests get them through the reward table | make gems a real currency now (a profile field, a payout, a way to spend them) |
| Q4 | Who sees the eruption | everyone in the round | only the player |
| Q5 | Splats on bots count | yes, while the rotation is mostly bots (one switch turns it off) | no |
| Q6 | Custom lobbies count | no | yes |
| Q7 | Keys | TAB / D-pad down / a touch button for the leaderboard; M and VIEW for the map | something else |
| Q8 | TAB in the lobby | yes, the running round's board + your quests | in rounds only |
| Q9 | Free reroll | none in v1 | 1 free reroll a week (adds a client→server request) |
| Q10 | Subtitle under QUESTS! | "New quests every week" | hide it; your own text |
| Q11 | Quest wording for Super Jump | "Super Jump to a teammate" (the game already says it) | "Jump to a teammate" (fewer Splatoon terms) |
| Q12 | The QUEST COMPLETE! banner | reuse the HUD's call-out slot | you design a banner in Figma first |
| Q13 | Progress pop-ups during a round | none; you see it on TAB, and the completion has the eruption | a small "+1 Pistol splat 7/10" line in the points feed |
| Q14 | All three done | nothing extra | a weekly bonus (e.g. +500 coins) |
| Q15 | The board's "Input" (device) column | leave it out of v1 | add it (needs a small client→server report) |

---

## 13. Gotchas from earlier work

- **Schema version race:** another session may bump the schema too. Read the live `Migrations.CurrentVersion`
  right before writing the step, and use the next free number.
- **Studio code isn't on disk.** InkSync / Rojo may overwrite Studio-only edits. Keep local copies, checksums and a
  rollback in `reference/quests/` (CHANGES.md + `code/`). Check each script's checksum before pushing, and push
  big sources through a local HTTP server. Check `lsof` for the port first; sessions have collided on ports.
- **LobbyController** sits at 199 of Luau's 200 top-level locals: put new state in a table or a new module.
- **Leave order:** check how DataService saves on `PlayerRemoving`. QuestService's last write for a leaver must
  land before that save; add a pre-save hook if the order isn't guaranteed.
- **Screen fades** write back the transparencies recorded at the start, so the first frame's changes vanish. Set
  starting transparencies when the screen is built.
- **Figma import:** AnchorPoint 0.5 everywhere; FitLine labels lose their UITextSizeConstraint; never name a child
  "Name". Re-read the frame right before building, because you edit while imports run.
- **Playtests:** QA `RunTests` aborts the live rotation round. Studio playtests write coins and quests to the
  Studio profile store, never the live one. Ask before starting a playtest, since you test in the same Studio.
- **Studio must be drawing** for tweens and timing specs. Run the full suite in `task.spawn` and read the result
  from an attribute, because a blocking call times out the MCP request.
- **`ServerStorage.Tests`:** execute_luau can't create instances there. Make the spec with a plain name, then
  rename it to `X.spec`.
- **Effects:** particle textures must be `rbxasset://` (`AudioFX/Quality.spec`), and uploaded glows go on
  billboards. Trails don't show in frozen Edit-mode frames. A capture right after a hold may miss BillboardGuis.
- **Studio had no place open** while this plan was written: every code fact above is from the 2026-10-08 mirror
  and the later notes.
