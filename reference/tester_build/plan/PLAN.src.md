# Tester build: the gameplay plan (2026-10-18)

**Request (you, 2026-10-18):** a detailed plan, with videos, of what to fix, polish and add in the gameplay, to get the
game ready for game testers. Mainly the gameplay for now. Include mock-up VFX, SFX, models, UI and anything else that
should be in the gameplay, each with videos. "If I'm missing anything else please add it."

**Status:** plan + mock-up videos only. Nothing in the WIP place was changed. The audit was read-only.

**Where things are** (`reference/tester_build/`)
- `PLAN.md`: this plan (built from `plan/PLAN.src.md` + `plan/items.py` by `plan/build_plan.py`).
- `plan/items.py` → `plan/items.json`: every plan item (ID, what, priority, effort, the audit findings behind it, video, decision).
- `audit/`: the read-only audit of the WIP place. `audit/areas/<AREA>.json` holds each area's report (what exists now,
  findings with evidence, assets, questions); `audit/audit_result.json` is the whole run.
- `videos/*.mp4` + posters: the 12 mock-up videos (§9).
- `preview/`, `models/`, `anim/`: the mock-up sources. `tools/`: the toolchain (`tools/README.md`).
- `sfx/bank/`: 73 placeholder sounds (WAV) made by `tools/sfx.py`, plus each video's extra bank `tools/sfx_*.py`.
- `models/export/`: the mock-up models as FBX, ready to import as placeholders.

---

## 1. Summary

- **The goal.** A tester who has never seen INKWAVE joins, learns what to do, plays several full matches against bots
  and each other on PC, phone and gamepad, nothing breaks, every action has clear visual and audio feedback, and the
  team gets their feedback and the numbers.
- **The audit.** 15 read-only reviews of the live WIP code (weapons, movement, ink, match flow, bots, abilities, HUD, VFX,
  audio, maps, characters, netcode, tester readiness, INKWAVE parity + IP, and every "owed" note), a skeptic re-check of
  every serious bug claim (56 checked, 4 refuted), and a completeness critic. 277 findings, merged here into
  **{N_ITEMS} plan items**.
- **The game is in good shape at its core.** Server-checked shooting with a full hit-feedback chain, squid and ink
  movement with VFX, the InkShot HUD, death screen, LoadoutSelect and Super Jump map, colour-blind inks, 59 admin
  commands, bots on 3 maps. No crash or data-loss bug was found (§3).
- **What stops a tester session today is mostly around the game, not in it:**
  - a server lets in 60 players but a round only fits 20, so the 21st is stuck in the lobby;
  - anyone can join;
  - a Robux card that can't be bought pops up on every join;
  - testers own only 3 of the 7 guns;
  - nothing in a match teaches the controls or says how to win;
  - there is no way to report a bug, and no play data is kept;
  - phone and pad players can't leave a match;
  - most of the last two weeks' features were only checked in Studio Play Solo with bots: never on a published
    server, a real phone or pad, or with two real people.
- **{N_GATE} gate items must be done before the first invite (§4).** Most are small (S). The big ones are the teaching
  minimum (G6), the Report button (G7), telemetry (G8) and the live smoke tests (G9, G10). Testers play a separate
  private copy of the game (G18), so your work in WIP never reaches a session by accident.
- **Then the feel pass (§5, P1):** CTF clarity, special telegraphs, weapon-balance outliers, finished slide and melee,
  per-gun sounds and real music, enemy-ink and jump-pad VFX, third-person reloads, teammate markers and BOT tags.
- **12 mock-up videos (§9)** show the planned UI, VFX, sounds (with audio), models (Blender) and animations, plus the
  first-match story and the fixes before / after. They are placeholders to show intent, not final art or audio.
- **{N_DEC} decisions are yours (§12).** Each has a recommended pick (★). Eight of them change something you decided
  before; they are listed at the top of §12, apply to tester servers only and come back with one switch (G17). Where an
  item would have undone a HUD choice of yours (the mode line, the magazine gauge, the key bar, overhead names), the
  item was changed instead. The decisions that change the build first: D1 access, D2 server size, D4 maps, D5 round
  length, D7 PvP split, D8 bots, D9 all guns, D10 special pacing, D16 teaching depth, D17 feedback, D22 IP, D38 where
  testers play.
- **Words used here.** *Round* and *match* mean the same thing: one game on one map in one mode. *Splat* is the game's
  word for a kill. *Bots* have three skill levels: Chill (easy), Fresh (middle, what every bot uses today) and Fierce
  (hard). A *lock* or *cooldown* is the wait before you can use something again. *Passives* are the 21 per-gun perks.
  *Pad* = gamepad. *Puppet* = the character model other players see. *Kill switch* = a setting that turns a feature off
  or back to its older version. Effort: S = under 2 h, M = half a day to a day, L = several days.

---

## 2. What testers will play (recommended scope)

| | Today | ★ For the first test | Decision |
|---|---|---|---|
| Where | WIP (where you and other sessions publish) | A separate private "INKWAVE Playtest" copy | D38 |
| Modes | TDM + CTF in a non-stop rotation | Same: TDM + CTF. Turf War stays out (IP plan D4) | D3 |
| Maps | Tidewater Plaza, Test Arena (bare grey test room), Testing Map (10v10 by your 10-09 request) | Tidewater + Testing Map at 5v5 for now; Test Arena out of the vote | D4, D2 |
| Round | 10 min; TDM first to 100 splats (your 10-04 pick), CTF first to 10 captures; up to 60 s sudden death; ~45 s between | 5 min; TDM first to 50, CTF first to 3; sudden death up to 30 s | D5 |
| Server | Max Players 60; rounds hold 20 | 20 per server (17 testers + 3 staff), one server per session | D2 |
| Teams | Friends first (your 10-05 request), so a group of testers fights bots together | Humans split evenly on tester servers, bots fill | D7 |
| Bots | Middle skill ("Fresh"), made-up names, real users' and friends' avatars, no marker (your 10-03 request) | Easy ("Chill") first, BOT tags, friends' avatars off | D8 |
| Weapons | 3 of 7 owned; passives on (your 10-13 call) | All 7 guns + both specials for testers; passives off | D9, D32 |
| Specials | Everyone, bots too, gets a one-shot Tidal Slam about every 11 s (your 10-16 10 s lock) | A 30 s wait after each use, for the test | D10 |
| Devices | Only tested on PC, in Studio | PC, phone, gamepad on PC; consoles later | D26 |
| Access | Anyone | Private + group Playtester role + server check | D1 |
| Data | Live save store | The playtest copy's own stores | D21, D38 |
| Anti-cheat | Kicks on | Log-only + visible notice | D19 |
| Voice | Spatial voice on | Off; Discord for talk | D39 |
| Paid / SOON | TEST BUNDLE card, Robux buttons, Z and LoadoutSelect SOON slots (your 10-16 / 10-17 picks) | Hidden for testers; lobby plates as designed | D15, D20 |

---

## 3. What already works (keep it)

- **Shooting:** server-authoritative (schema → sequence → clock → rate → muzzle → ink → gun rules), lag rewind up to
  0.3 s, client-predicted tracers and ammo, a trigger gate after death, straight shots. Every hit drives a tick, a head
  ding, crosshair tint (white / gold / red), damage numbers, enemy bars and sparks.
- **Seven Ivory guns** with models, muzzle rigs on the visible barrel, per-class crosshairs, ADS zoom, quick melee, inspect,
  21 passives.
- **Movement:** INKWAVE's numbers and rules, predicted, with a 15-ray camera, FOV / shake / sensitivity / invert / aim-assist
  settings, and a lag-tolerant validator (since 10-12).
- **Ink:** server-owned grid replicated to every client with resync, EditableImage paint with quality tiers, paint-matched
  VFX colours, colour-blind palette end to end.
- **VFX:** 25 recipes in the new ink look (death goo, squid, Super Jump, coins, muzzle, impacts), all pcall-wrapped, so no
  effect can break a session.
- **Screens:** GameplayHUDNew, InkShot death screen, LoadoutSelect, InkShot Teleporting map, InkShot Settings, the
  round-end show, map vote, leaderboard, quests.
- **Bots:** an INKWAVE-ported brain with per-map nav grids, squid travel, wall climbs, grenade aim, CTF and TDM tactics, a 4 ms
  budget.
- **Ops:** 59 admin commands and a dashboard, rollback switches on nearly every recent feature, a 6,000-test suite.

**Checked and not a problem** (claims the skeptics refuted): bots' Movement.Flight reports don't make bots or humans lose
trust, drop a flag or get kicked (BOTS-4, MOVE-2, NET-4: they are log noise, see N5); TestingMap's grid textures don't
cover the ink in live captures (INK-2).

---

## 4. Gate: before the first invite

These {N_GATE} items must be done before the first invite. None is a proven crash: G15 (Reset Character) is the one
possible softlock. They are the access, setup, teaching, feedback and verification work without which a session can't
be run fairly or its results can't be read. Most are small. G6 is a heading: its work is the four rows U1-U4 (also in
§5 "Teaching").

<!--TABLES:gate-->

---

## 5. Fix, polish and add, by area

Priority: **Gate** = before the first invite; **P1** = before testers, the feel pass; **P2** = good, can follow the first
session; **Later** = after the test. Effort: **S** under 2 h, **M** half a day to a day, **L** several days. Kind: fix
(a bug or risky behaviour), polish (works but rough or unclear), add (missing), check (a test or a setting). The audit
findings behind each item are in `plan/items.json` (field `src`) and `audit/areas/`.

<!--TABLES:teach,tools,combat,move,match,ctf,hud-->

---

## 6. The asset lists: VFX, SFX, models, animation

The mock-ups in the videos are placeholders. Real assets must be uploaded **under the group** (personal uploads fail on
live servers, CRITIC-12), and audio needs moderation lead time.

<!--TABLES:vfx,sfx,models,anim-->

**Already in and staying** (from the audit's asset lists): ink shot trails, impacts and body hits; the muzzle shot; the
sniper laser / charge / beam; rocket and grenade visuals; squid form, dive, emerge and wakes; death goo; coins; Super Jump
trail, marker and landing; spawn pop and protection flash; kill flash and FOV punch; incoming-damage arcs; enemy-ink
border; team outlines; 7 gun models and the ink backpack; locomotion, squid, aim, recoil, throw, Tidal Slam, inspect,
6 emotes and results poses; the 6-bus audio engine with 100 cues and volume sliders.

---

## 7. Maps, bots, performance, IP

<!--TABLES:maps,bots,perf,ip-->

---

## 8. After the first test

<!--TABLES:later-->

---

## 9. Videos

All 1920×1080, 30 fps, rendered frame by frame from the mock-ups (no screen recording). Captions name the plan item
IDs. Sounds are synthesized placeholders (`tools/sfx.py`) and macOS voices for the announcer option: they show what
each moment should feel like, not final audio.

<!--VIDEOS-->

---

## 10. Build order

| Step | What | Items | Time |
|---|---|---|---|
| **T0 Decide** | Answer the ★ decisions (§12), at least D1, D2, D4, D5, D7, D8, D9, D10, D16, D17, D22 | – | 1 day |
| **T1 Quick gates** | Settings and small code: the playtest copy, server size + gate, release checklist, freeze, the TesterBuild switch, hide paid / SOON, all guns, anti-cheat mode, Reset handling, leftovers, wrong tips, save-store guard | G18, G1-G5, G11, G12, G15-G17, F13, G13 | 1-2 days |
| **T2 Testers in mind** | Teaching (controls card, splash + your ink, tips), Report + repro trail + session code, telemetry, data deletion, build line, rating, known issues, today's tasks, admin Playtest page, round length, lobby card, PvP split, BOT tags, the role sheet, the onboarding pack | G6 (U1-U4), G7, G8, U13, U15-U17, U19-U23, K1-K3, F3, U8, C7, G14, G19 | 3-5 days |
| **T3 Feel pass** | Combat outliers, specials pacing + telegraphs, slide, melee, ghost grenade, CTF (Q1-Q5), per-gun sounds, music, ready pings, stingers, enemy-ink / jump-pad / force-field VFX, reloads, teammate markers, phone controls, haptics, comfort toggle, maps, bots, perf fixes, words pass | P1 items in §5-§7 | 1-2 weeks |
| **T4 Prove it** | Smoke tests A-F, the performance gate, one server + rejoin, the rollback rehearsal, the run-sheet dry run with 2-3 friends | G9, G10, G20, G21, G14 | 2-3 days |
| **T5 First session** | 45-60 min, 6+ humans, then triage → P2 and hotfixes | – | – |

**Running it in parallel.** As with LoadoutSelect and GameplayHUDNew, split T2-T3 into sessions that each own a set of
scripts (a CONTRACT.md naming who owns which script, checksum-guarded pushes, no playtests while others push, the lead
runs the suite and live checks one at a time). A good split: **(1) server + ops** (G1, G5, G8, G12, G13, G17, K1, K3,
F3, C1, C2, U20-U23, admin page), **(2) HUD + teaching** (F2, U1-U8, U13-U17, G7 UI, G11), **(3) CTF** (Q1-Q5 + MD1), **(4) audio**
(S1-S22, music), **(5) VFX + animation** (V1-V17, AN1-AN7), **(6) maps + bots** (MP1, MP2, B1, B2). Freeze (G3) first.

---

## 11. Tester operations (drafts)

**Test questions (what the first session must answer)**
1. Does a new player learn swim-to-refill within their first 2 rounds? (telemetry: first squid-refill event; survey)
2. How does time-to-splat feel per gun? Is any gun clearly best or useless? (weapon telemetry; survey 1-5 per gun)
3. Do phones hold 30+ FPS in a full round? (FPS by device)
4. Is Capture the Flag understood: who has the flag, where to take it? (observation; survey)
5. Is a 5-minute round the right length? Did anyone quit mid-round, and why? (quit events; survey)
6. Bugs: any softlock, missing sound, unclear screen? (Report forms)

**Tester script (in-game "today's tasks" list)**
1. Join, read the controls card, deploy.
2. Play one round vs Chill bots. (Refilling is left out on purpose: test question 1 measures whether the game teaches it.)
3. Try all 7 weapons over the session (they're all unlocked) and both specials.
4. Play one Capture the Flag round. Carry the flag once.
5. Super Jump to a teammate once (M).
6. Leave a round with Lobby (L / Settings > Leave) once.
7. Report anything odd with F8 (or Settings > Report). Rate each match.
8. After the session: the 6-question survey (link in the experience's social links).

**Survey (after the session, 6 questions):** fun 1-5; what felt best; what felt worst; which gun was strongest /
weakest; anything confusing; would you play again (yes / maybe / no).

**Staff run-sheet**
- *Before:* publish the frozen build (G3); version line reads the expected build; server size 20; private server link
  ready; kill-switch sheet open (G14); admin dashboard Playtest page open; known-issues card updated.
- *During:* three staff jobs. Host: announces, starts rounds, sets bots, watches the Playtest page. Note-taker: watches
  one first-timer for 10 minutes without helping. Triager: reads Report forms as they come in. Round order: 1 round vs
  easy (Chill) bots → 2 humans-only rounds (admin command `bots 0`) → 1 CTF round → free play.
- *After:* export the session (U23); sort each problem into hotfix now / fix before the next session / later; update
  the known issues; decide: hotfix or next build.

**Kill-switch sheet (G14):** one line for each switch that turns a feature off or brings back its older version
(today each is a Studio setting, so flipping one mid-session means edit, publish and move servers), plus the G17
TesterBuild reversals. The switches already in the place (MeleeConfig.Enabled, SlideConfig.Enabled,
EmoteService / EmoteController Enabled, HudNewInput / GameplayNewInput, MatchEndConfig.Enabled, GameplayHUDScreen Layout,
SplattedScreen Layout, EquipScreen Version, LoadingScreen Style, CrosshairStyle, MotionStyle, LobbyWalk CameraStyle,
UiScreens.OpenWipe Enabled, WeaponTuning Enabled...): path, what it reverts, risk. Add an admin `flag` command for a
whitelist of safe switches, broadcast with MessagingService.

---

## 12. Decisions for you

★ = recommended. The first column says whether it blocks the build (B) or can wait (W).

**★ picks that change something you decided before.** Each is for tester servers only and comes back with one switch
(G17): D2 TestingMap 10v10 (your 10-09 request) → 5v5 · D5 TDM to 100 (10-04) → 50 · D7 friends on one team (10-05) →
split · D8 bots that look like real players (10-03) → BOT tags, friends' avatars off · D10 the 10 s special
(GameplayHUDNew D9, 10-16) → 30 s · D14 melee reach 2.6 (GameplayNew D7, 10-14) → ~5 · D15 the Z and LoadoutSelect
SOON slots (10-16, 10-17) → hidden · D32 passives on (10-13) → off. Items that would have undone a HUD choice of yours
were changed instead: F2 (no mode line, GameplayHUDNew D16), U5 (magazine gauge and no round count, 10-07; no LOW INK
text, 10-12), U6 (no extra key hints, GameplayHUDNew D14), U7 (overhead names only with a title, Titles D3), U3 (no extra
swatch on the top bar).

| | Decision | Options | ★ Pick |
|---|---|---|---|
| B | **D1 Who gets in** | A: private + group Playtester role · B: public link + rank check · C: UserId list | ★ A, plus a server-side rank check as a safety net (G1) |
| B | **D2 Server and team size** | 20 per server, 5v5 + bots · keep TestingMap 10v10 (your 10-09 request) · bigger | ★ 20 per server; TestingMap at 5v5 until G10 passes (one MinTeamSize line, back with G17) |
| W | **D3 Modes** | TDM + CTF · add Turf War · add FFA / Gun Game | ★ TDM + CTF (Turf War is the IP plan's D4) |
| B | **D4 Maps** | Tidewater only · Tidewater + TestingMap · all three | ★ Tidewater + TestingMap with the code-side ink fixes (renaming it and any geometry edits are yours, MP2); Test Arena out |
| B | **D5 Round length** | 10 min / 100 / 10 (today; TDM 100 is your 10-04 pick) · 5 min / 50 / 3 · 3 min (INKWAVE) | ★ 5 min, TDM 50, CTF 3, sudden death up to 30 s, on tester servers |
| W | **D6 Between rounds; leaving** | back to lobby (today) · stay queued; pay for time played · a one-line note on the Lobby row | ★ stay queued for the next round; pay for time played (L stays one press, your 10-11 ask) |
| B | **D7 Teams** | friends together vs bots (today, your 10-05 request) · split humans evenly · per-server switch | ★ per-server switch, split on tester servers, friends-first everywhere else |
| B | **D8 Bots** | A: BOT tag + neutral looks · B: BOT tag + friends' avatars off; made-up names and random avatars kept (your 10-03 request) · C: as today | ★ B on tester servers, Chill → Fresh, a live difficulty switch |
| B | **D9 Weapons for testers** | earn with coins · tester grant (no permanent ownership) · real grants | ★ tester grant |
| B | **D10 Special pacing** | 10 s lock (today, your 10-16 pick) · 30 s lock · 10 s with no instant-kill slam | ★ 30 s for the test (one value, back with G17), tuned from telemetry |
| W | **D11 Special telegraphs** | loud (danger ring + armor glow) · subtle glow · none | ★ loud: ring on the ground, glow on the slammer |
| W | **D12 RPG and grenade limits** | RPG: as today (no cooldown, your 10-16 pick; fires every ~2.2 s; a direct hit always splats) · RPG: 6-10 s re-arm, direct hit 120 · Grenade: as today (10 s + 50 ink) · Grenade: one limit only | ★ RPG 6-10 s re-arm and no one-shot on a direct hit; grenade unchanged, its slot greys out below 50 ink with no text (U5) |
| W | **D13 Gun balance and pace** | fix the outliers now · test as-is and measure · also slow the pace (0.5 s AK splat, 1.3 s regen) | ★ fix the shotgun (one shot inside ~6 studs), rifle drop-off and the Burst head burst; keep the pace and judge it with the role sheet (C7) |
| W | **D14 Melee** | 2.6 studs, 3 hits (today, your GameplayNew D7 pick of 10-14) · ~5 studs + lunge · 2 hits | ★ ~5 studs + small lunge, 3 hits (70 damage, wind-up and cooldown kept) |
| B | **D15 SOON items** | keep as teaser (your 10-16 / 10-17 picks) · hide for testers | ★ hide the Z slot and LoadoutSelect's SOON abilities on tester servers (one attribute each, G17); lobby plates as designed |
| B | **D16 Teaching depth** | controls card + objective + tips · plus a practice area · coach marks for 3 matches | ★ card + objective + tips (practice area later, L7) |
| B | **D17 Feedback** | in-game Report (DataStore + dashboard) · Discord · external form · all | ★ in-game Report + 1-tap rating, Discord for talk, a 6-question survey |
| B | **D18 Telemetry** | Creator Hub custom events · private DataStore · both | ★ both (dashboards + raw records you can read) |
| B | **D19 Anti-cheat** | kicks on · log-only + notice | ★ log-only for the closed test |
| B | **D20 Paid content** | hide · create the products | ★ hide everything paid for the test |
| B | **D21 Save data** | live store · separate playtest store, wiped later · keep progress | ★ separate store; testers keep a Playtester title |
| B | **D22 Outside eyes (IP)** | nothing · credits + permissions (I1) · plus the words pass (your open IP D5) · plus the patent-close rules (I2) · plus the squid decision (I3) | ★ I1 before any outsider; the words pass and I2 after you answer IP D5 / D6, before a public test; I3 before launch; no recording or streaming in the closed test |
| W | **D23 Gun sound direction** | wet ink pops (today) · punchy gun + wet ink tail · real-gun | ★ punchy body + wet ink tail; buy or commission a pack |
| W | **D24 Music** | APM library tracks · other Creator Store tracks · original | ★ library tracks now (lobby, battle, final, results), original later |
| W | **D25 Announcer** | none · a few lines | ★ none for the first test |
| B | **D26 Devices** | PC only · PC + phone + pad on PC · plus consoles | ★ PC + phone + pad on PC |
| W | **D27 Ink colours** | rotate all 5 pairs · rotate safe pairs only · lock one pair | ★ rotate only pairs without red or green (drops Aqua/Cherry and Bubblegum/Mint, which clash with the red / green outlines) |
| W | **D28 Teammate markers** | chevron in team ink · name in team ink (would reverse Titles D3) · thin outline | ★ chevron in team ink, no name |
| W | **D29 Default controls** | as today · phone Toggle Squid on, PC Q as a 2nd squid key, pad FPS preset | ★ phone Toggle Squid on and PC Q as a 2nd squid key; the pad FPS preset opt-in only (your 10-07 L3-click zoom stays the pad default) |
| W | **D30 Comfort** | honour Roblox Reduce Motion · our own "Screen effects" toggle | ★ our own toggle, off by default (Reduce Motion stays ignored, your 2026-10-12 choice) |
| B | **D31 Reset Character** | greyed out · splat and respawn | ★ greyed out |
| W | **D32 Passives** | on (today: you turned the effects on 10-13) · off for the test | ★ off on tester servers (one switch, G17), so balance feedback is on equal numbers |
| W | **D33 Phone VFX** | Medium (today) · Low by default + automatic step-down when FPS drops | ★ Low by default on touch devices; drop one effects level when FPS stays under ~40 for 5 s, back up after a minute above 55 |
| W | **D34 Respawn screen** | picker at 0.76 s (today) · after the card lands (~2 s) · on a key | ★ after the card lands |
| W | **D35 Haptics** | off · on by default | ★ on for pads, light on phones, a setting to turn off |
| W | **D36 Hit ticks at high ping** | server-confirmed only (today) · predicted tick first | ★ keep confirmed for the first test; revisit with lag data |
| B | **D38 Where testers play** | WIP (today's experience) · a separate private "INKWAVE Playtest" experience | ★ a separate private copy (G18): your WIP publishes never reach a session, and tester data stays apart |
| B | **D39 Voice chat** | on (today) · off for the closed test | ★ off; Discord for talk (tester ages unknown; spatial voice reaches enemies) |
| W | **D40 Always-on mode line** | no line, the splash tells the goal (your GameplayHUDNew D16) · a small "TDM · First to 50" line under the clock | ★ no line; add it only if the first session shows testers miss the goal (hidden during the last-10-s countdown) |
| W | **D37 Hotfixes** | wait between sessions · publish, then move players to new servers (Creator Hub 'Migrate to latest update') | ★ move servers between rounds, after an announcement; no profile schema changes during the test (G21) |

---

## 13. Smoke tests (G9)

Run on the published, frozen build. Record each in `reference/tester_build/build/SMOKE.md`.

**A. Core loop on PC** (the death card, its SPAWN and LoadoutSelect were rebuilt 10-17/18 and never played on screen)
1. Lobby SPAWN / F deploys (the only way in).
2. A real bot splat shows the killer's gun, skin and HP; SPAWN goes grey → lime.
3. Space / click respawns; the automatic respawn fires at ready + 5 s.
4. Respawn picks apply; the picker locks at RespawnAt − 1.4.
5. M and Tab work while dead.
6. Lobby L is refused in combat; redeploying works; you hold your own loadout after it.

**B. Phone and gamepad** (real devices, not only the Device override): LoadoutSelect and reaching the lobby SPAWN on an
844×390 phone; GameplayHUDNew; the death card's SPACE / A; the Super Jump map; InkShot Settings; match-end LOBBY;
emote wheel; lobby plate; aim-assist pull on a real target.

**C. A published session with 2+ real accounts:** the second account sees every image; 2-player melee (hit marker,
damage arrows, swing seen); emotes, titles and crates seen by others; the slide seen by others (fails until C4).

**D. Every gun and ability live:** sniper charge, RPG re-arm, shotgun, pistol, burst rifle (never fired live);
white / gold / red ticks; gauge pulse and recharge; map-open gate; straight shots; G cooldown (a G press never reached the
game in the last test); X lock; melee on a bot; passives (if on); pad B closing the emote wheel doesn't throw a
grenade; B drops a carried flag.

**E. Round end on every map:** MVP framing on each map; GUI inset; Victory arm snap; splat wipes; a draw, a CTF round, a
round under 5 players; pad / phone LOBBY; the vote's stale "NEXT!".

**F. Netcode and the rest:** an alt at ~300 ms + 2 % loss for 3 matches only reaches "Watch" (watch the hard
Movement.Flight / Teleport and Bomb.Origin / Rate classes, which can still escalate); shots during jump-pad
launches count; a 2-3 s freeze while carrying the flag doesn't drop it; full speed at 15-20 FPS; far enemies don't
re-pop; audio VerifyCatalog on a published server and each slider; admin dashboard as a non-admin; quests while splatted.

**Performance gate (G10):** phone ≥ 30 FPS in fights over 3 matches with no out-of-memory; server heartbeat ≥ 55 with 20
bots; memory growth < 10 % per round over 5 rounds on one client.

---

## 14. Risks

- **Shared Studio, no git.** Parallel sessions and syncs can overwrite each other: freeze first (G3), contract the files.
- **Phone performance is unknown.** If G10 fails, phones go to Low effects (V15) and TestingMap stays at 5v5 or leaves
  the pool. Default phones to Low paint only after MP2: on Low today, every TestingMap wall is left without ink.
- **Reversing your own picks.** Eight ★ picks change earlier decisions of yours for the test; if you'd rather keep any
  of them, say which and the plan adapts (G17 keeps them all one switch away).
- **Feedback skewed by bots that look like people** until U8 lands.
- **IP:** outside testers can record. I1 before any outsider; no streaming in the closed test (D22).
- **Moderation lead time** for new audio and images; upload under the group.
- **Timeline:** T1-T4 is roughly 2-3 weeks of focused work with parallel sessions; the gate alone is about a week.

---

## 15. How this plan was made

- **Plan review (workflow, 4 agents):** accuracy against the audit (26 edits, including one that would have deleted
  every player's backpack), your past decisions and taste (24 edits: items changed or reversals stated), gaps (9 new
  items, e.g. a separate playtest copy, onboarding pack, one-server join, schema-safe rollback, repro trail, data
  deletion, today's tasks, session readout, weapon role sheet) and plain language (15 edits). All applied.
- **Audit (workflow, 72 agents, read-only):** 15 area readers over the live WIP place (Studio MCP read tools) and the
  project notes; a skeptic re-checked each P0/P1 bug claim against the code (56 checked: 4 refuted, many priorities
  lowered from P0 to P1, because they were QA gates rather than code bugs); a completeness critic added 14 findings
  (playtest brief, Reset Character, PvP split, rumble, release checklist, hit-stop, team chat, translation, asset
  ownership, kill switches, client soak).
- **Videos (workflow, 12 build agents + 12 checkers):** canvas mock-ups over real in-game stills (`preview/mk.js`),
  synthesized placeholder sounds (`tools/sfx.py`), Blender turntables and blocky animation (`tools/turntable.py`),
  frame-exact capture in headless Chrome and AVFoundation encoding (`tools/record.mjs`, `tools/mp4`, `tools/muxav`).
