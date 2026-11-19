# Admin Dashboard: BUILT + LIVE in WIP (2026-10-14)

**Request:** "Lets make this live. Use the skill to import this UI from Figma into the WIP place, implement the plan,
replace the current one with this one." + "Go with recommendations". Every ★ decision in `../PLAN.md` §11 was taken.

**Records**
- **Plan:** `../PLAN.md`; the preview and videos are in `../preview`, `../videos`.
- **Figma import:** `reference/admin_dashboard_figma_export/README.md`. Figma "AdminPanel v2" `852:146`; the user's
  AdminPanel `822:2425` is untouched.
- **Contract for the helpers:** `CONTRACT.md`.
- **Per-area records** (before / after copies, exact hunks, rollback): `agents/commands/CHANGES.md`,
  `agents/weapons/CHANGES.md`, `agents/movement/CHANGES.md`, `agents/match/CHANGES.md`.

Checksums below are `(h*31+byte) mod 2^32` of the whole source; local copies are in `code/`.

## 1. What is live

- **The dashboard**
  - Admins only (AdminConfig UserIds 2353469988, 68666864).
  - Opens with `]`, the gold Admin badge left of the lobby gear, or the match HUD's `Admin ]` row above `Lobby L`.
  - Pages: Powers (your 6 rows + 10 new), Players, Match, Data, Moderation.
  - Every row goes through the `\` bar's request path, `AdminController:Run`. The server re-checks the admin list,
    re-reads the arguments, runs the guards and writes the audit log.
- **The `\` command bar is kept** (D10 A). The dashboard's Moderation › Command Bar opens it. The dashboard is now the
  admin panel you open from the HUD and with `]`.
- **Powers**
  - Stored per player for the server session by `AdminService.Powers` (D2 A) and mirrored to `Admin*` Player
    attributes.
  - In the lobby they are armed, and the toast says "starts when you deploy".
- **15 new commands** (`agents/commands/CHANGES.md`): infink, explosive, oneshot, bigink, infspecial, fastrespawn,
  autoaim, speed, jump, firerate, unweapon, spectate, pausetimer, freezebots, rotation, fillink, shutdown.
  - god, fly and weapon gained an explicit state / until argument.
  - 59 commands are registered.

## 2. Coordinator's scripts

| Script | Checksum | What |
|---|---|---|
| `ServerScriptService.Server.Services.AdminService.Powers` (new) | 1050429017 | The session power store (pure); every hook reads it |
| `ServerScriptService.Server.Services.AdminDashboardService` (new unit) | 1519994362 | Gives `ServerStorage.AdminUi.AdminDashboardScreen` to IsAdmin players only (D1 A). Rollback: attribute Enabled = false |
| `ServerStorage.AdminUi.AdminDashboardScreen` (new template) | — | A copy of the Figma import, with Version = "AdminDashboardV2" and DisplayOrder 88 |
| `ReplicatedStorage.Shared.Config.AdminDashboardConfig` (new) | 954986339 | Pages, rows → commands, motion numbers |
| `StarterPlayerScripts.Client.Controllers.AdminDashboardController` (new unit) | 781483551 | Lifecycle, `]` key, request queue, state from attributes, DevBridge (Studio). Rollback: attribute Enabled = false |
| `….AdminDashboardController.DashModel` (new) | 1000788615 | Pure: argument tokens, options from the commands' ArgTypes, labels |
| `….AdminDashboardController.DashView` (new) | 1027493571 | Binder + every animation (PLAN §6) |
| `….AdminDashboardController.HudEntry` (new) | 1148008515 | Lobby badge + match row, injected at runtime (the HUD templates are untouched) |
| `StarterPlayerScripts.Client.Controllers.AdminController` | 1484484591 → 1894347458 | + `:Run(name, args, callback)`, `:GetCatalog()`, `:BuildEnv()`; `pending.Callback`. Copies: `before/AdminController.lua`, `code/client/AdminController.after.lua` |
| `ServerStorage.Tests.Admin.DashboardConfig.spec` (new) | 3339017358 | 7 tests: 16 plates per page, **no dead buttons** (every command and argument exists) |
| `ServerStorage.Tests.Admin.DashboardModel.spec` (new) | 856668584 | 14 tests |
| `ServerStorage.Tests.Admin.DashboardView.spec` (new) | 795256087 | 8 tests on the real template |

## 3. Tests

- **Dashboard specs:** DashboardModel 12/0 then 14/0 after the fixes, DashboardView 8/0, DashboardConfig 7/0.
- **Helpers' filters:**
  - Admin 588/0/1, Core/Contracts 10/0;
  - Damage 199/0, NoClientDamage 3/0, Paint 182/0, Character 281/0, Combat 66/0, Weapons 358/0;
  - Movement 158/0, Camera 154/0, Squid 74/0;
  - Match 631/0, Rotation 114/0, Respawn 115/0, Specials 40/0, Bots 117/0, Data 410/0, Quests 92/0.
- **Full suite:** 5520 passed / 7 failed / 92 skipped, with Studio not drawing. The 7 are the known ones:
  - 6 tween-timing specs: LobbyDrips, LobbySpawnShine ×2, UiFx ×2, UiFxOoze;
  - the TestingMap validation.

## 4. Live playtest (2026-10-14, WIP)

- **Boot:** AdminDashboardService gave the screen; the client logged `[AdminDashboard] ready`. The lobby badge was
  placed next to the gear, and the match row was placed but hidden in the lobby.
- **Lobby:** Infinite Ink, Speed 2.00x and Invincibility reached the server. The Player attributes were set, the
  toasts said "· starts when you deploy", the badge counted 3, and the badge stepped aside while the panel was open.
- **Deploy:** Quick Actions "Deploy" (`respawn me`) put the player in the round.
- **Match:** Explosives, One-Shot, Rapid Fire 2x, Infinite Special, Instant Respawn, Big Ink and Auto Aim were all OK.
  The server check confirmed:
  - Invulnerable on;
  - ink 100 after spending 60;
  - every power flag set;
  - movement checks exempt;
  - clock paused, bots frozen;
  - AdminBlast present.
- **Players page:**
  - target Bots → Splat: "Splatted 19 bots";
  - Go To with a group refused locally;
  - target me → Splat → back in the round after 1.66 s (Instant Respawn).
- **Pause Timer / Freeze Bots off:** "clock resumed with 473.6 s left" (the same number it paused at); bots moving
  again.
- **AdminBlast:** splash on 10 bots, all blocked by the base forcefields, because the frozen bots stood in their own
  base (existing game rule).
- **Logs:** no errors on the client or the server.

**Fixed after the playtest** (pushed once the Equip session's playtest ended):
- one-player rows sent a bare UserId; the Player wire is `"me"` / `"u:<UserId>"`, so Kick / Stats said "Pick one
  player";
- weapon lists showed ids and the 3 hidden INKWAVE guns (now ItemCatalog DisplayName, hidden skipped);
- raw target labels (`me`, `all`) → You, Everyone, Team Tangerine;
- an unmatched dropdown left its list frame behind (now removed at once);
- Name Tags showed "Pick" before its first sync;
- the Players page target list borrowed `freeze`'s argument, which needs a body, so in the lobby it dropped You,
  Everyone and lobby players (now `respawn`'s argument).

**Re-test playtest after the fixes:**
- the weapon list reads ASSAULT RIFLES › Ink AK, Ink Burst Rifle … EXPLOSIVES › Ink RPG, with no hidden guns;
- picking Ink Sniper answered "Gave you the Ink Sniper until changed · starts when you deploy";
- Data › Stats showed a 7-line card (coins, level, XP, K/D, matches, items);
- Moderation › Kick on yourself answered "You can't kick an admin";
- only one dropdown list ever exists;
- the specs after the last push: Admin/Dashboard 29/0, Admin 590/0/1.

## 4a. Parallel live checks (2026-10-14, four sessions; results in `live/<area>/RESULTS.md`)

Studio was not drawing during these playtests (ViewportSize 1×1), so every check driven by RenderStepped is listed
as NOT RUN, never as passed.

- **Weapons** (`live/weapons/RESULTS.md`): **all 22 server checks PASS**, no weapons-area bug, no script changed.
  - Infinite Ink on AK / Shotgun / RPG: the magazine stays full; off → one round per shot again.
  - Rapid Fire 3×: every shot accepted with no security reports; after the drop to 1×, the 1 s ease ends and the
    server enforces 1× again.
  - Explosives: one blast per AK / Shotgun / Sniper shot; the RPG is unchanged; the client played 5 of 5 fireballs.
  - Big Ink: radius ×2 (cells ×3.95), roller band width ×2; base forcefields still clip.
  - One-Shot: splats outside a base; spawn protection and teammates stay safe; only Weapon / Bomb hits.
  - Bots with Infinite Ink, Explosive, One-Shot and Big Ink: all pass; all off → normal.
  - NOT RUN (needs drawing): real trigger pulls, the HUD gauge, client cadence at 3×, seeing / hearing the fireball,
    Big Ink on screen.
  - Note: Big Ink also doubles the victim's death burst (it paints with the killer's CombatantId). Consistent with
    "every Paint with a CombatantId"; left as is.
- **Movement, rounds 1–2** (`live/movement/RESULTS.md`; round 2 with Studio drawing): **every check PASS**, with
  one fix.
  - Speed ×0.5 / 2 / 3 exact on the ground, dry squid, swimming and climbing. After review fix #3: 0.5× is not
    exempt, 2× / 3× / Jump 4× are, and there were 0 Movement flags at any scale.
  - Super Jump 2× / 4× apex as the formula says.
  - Fly: hover, 40 studs/s, lands when off, Space +40.0 / Ctrl −39.7 studs/s.
  - Lobby walker 0.5× / 1× / 2× / 3× speed and 1× / 2× / 4× jump.
  - Auto Aim on a mouse: off, no pull; on, aimed in 199 of 199 frames, pull toward the bot.
  - Spectate: lobby and match follow, wheel zoom, clean give-back in both.
  - **Fixed:** the free-mouse drag orbit in the lobby turned nothing (Delta 0 with a free mouse). It now uses mouse
    location differences: AdminSpectate 2967605439 → 270108831, spec 4236451937, Camera 156/0.
  - Not verifiable in Studio: the locked-mouse orbit in a match (Studio's virtual mouse gives Delta 0; the game's
    own aim doesn't turn either).
  - Captures in `live/visual/`:
    - `2_players_page_match.jpg` and `3_weapon_dropdown_open.jpg` look right;
    - `1_match_hud_admin_row.jpg` showed the "Admin ]" row hidden under the GameplayNew HUD's "Inspect V" (fixed
      below, §4b).
  - The review's UI fixes were seen live: Players starts at "Pick a player"; Everyone → Splat turns red "Sure?" and
    sends on the second press.
- **Match** (`live/match/RESULTS.md`; 3 playtests, Studio drawing): **9 of 10 PASS, 1 fixed**.
  - Instant Respawn (server), Infinite Special, Pause Timer (the clock holds and resumes from the same second; no
    call-outs while paused), Freeze Bots (this round and the next), Paint Map (100 %, client hash equal), Rotation
    off / on, rewards (skipped after a power, paid in the next round), God (respawn, Super Jump, off, sea) and a
    power armed in the lobby: all PASS.
  - **Fixed:** a `changed` admin gun was lost at every spawn, because the spawn's own loadout equip runs after
    Respawned. PowerEffects now re-checks the gun deferred (`SettleWeapon`): PowerEffects 1766566060 → 2068642877,
    spec 25/0.
  - Safety cap from review #1: MatchMachine 1363804990, MatchConfig `MaxClockPause = 600` (2642368631),
    AdminMatchTools 15/0.
  - **Instant Respawn and the Equip frame:** with the power the frame never opens. Its open rule needs about 2.45 s
    before the automatic respawn, and the power respawns at 1.5 s. **Decision (coordinator, following PLAN D7 A):**
    keep it. Instant Respawn means no wait and no frame; the admin changes guns from the dashboard's Equip Weapon.
    Option B, if wanted later: one line in `RespawnService.Adapter` (players' automatic respawn 3 s under the power,
    still ready at once).
  - Specs after: Match 633/0/15, Admin 610/0/1, Respawn 117/0, Rotation 115/0/4.
- **All reported checksums verified live** at 21:03 (13 scripts across the four areas).

## 4b. Code review fixes (2026-10-14, coordinator's files)

The review session read every changed script (`live/review/FINDINGS.md`: 13 findings, no way for a non-admin to
run a command or forge a power). The coordinator fixed the findings in its own files:

| # | Finding | Fix |
|---|---|---|
| 2 | Text over 64 bytes (kick/ban reason, announcement) broke the DebugCommand schema and reported the admin | DashModel sends a Text argument through `ArgTypes.Text.Encode` like the `\` bar (Span text → 64-byte chunks before the confirm flag); any other string over 64 bytes is refused locally ("That's too long"); a blank stored reason is left out |
| 4 / 10 | A power on a non-admin cancelled their rewards; Spectate counted as a power | `Powers.UsedThisRound` counts only IsAdmin players and ignores Spectate (also never marks the round for Spectate) |
| 5 | One-click mass actions on the Players page (target "all" by default) | The Players page starts with no target ("Pick a player"); Splat and Give Coins buttons are `Mass`: aimed at a group, the first click turns the button red "Sure?" for 3 s, the second sends |
| 7 | Answers that arrived while the panel was closed were lost | The controller shows them on the `\` bar's toast (`AdminController:ShowResult`, always on screen); the row still gets its OK/refused state |
| 8 | A late reply after a timeout was credited to the next request with that name | AdminController remembers timed-out command names for 10 s; the next reply with that name is shown on the bar toast and never credited to the newer request |
| 9 | Ban with no length picked put the reason in the duration slot | Ban Length row has `StoreDefault = 86400` (the 1 day its placeholder shows) |
| 12 | Connection lists grew for the session | Dropdown item connections live and die with the list frame; HudEntry keeps one connection group per injection and drops it when re-injecting; Powers keeps one CombatantId watch per player and drops it in ForgetPlayer |
| 13 | Gamepad / touch input | Toggle halves come from the press's own position (a finger on a touch laptop); gamepad: first control selected on open, D-pad steps a selected slider (sent 0.45 s after the last step), B closes an open list first; slider drags follow their own finger. No gamepad button opens the panel (admins use keyboard) |
| Uncertain | Slider drag with two fingers | Fixed with #13: a touch drag only follows and ends on its own touch |
| Live check | The match HUD's "Admin ]" row sat under GameplayNew's "Inspect V" (only the "1 ON" chip showed) | HudEntry takes the first free slot in Lobby's column (below Lobby on GameplayNew: Y 1.4292, verified in a playtest; above it on the old HUD) |
| Live check | A lobby power's toast could miss "· starts when you deploy" | The controller decides that from when the request was sent, not when the answer arrived |

The server-side findings went to their owners. Done (`live/review/FIXES.md`, `agents/commands/CHANGES.md` §
Review fixes; Admin specs 605/0/1 in the review session's own playtest):
- **#1 (review session):** when the last IsAdmin player leaves, PowerEffects `PlayerLeft` resumes a paused clock,
  unfreezes bots and turns rounds back on (verified live). admin-match-live added the safety net in MatchMachine: a
  paused clock resumes by itself after 600 s.
- **#3:** Speed / Jump exempt only an IsAdmin player or a bot, and only above 1×. A slow-down never exempts
  (verified live: 0.5× not exempt, 2× exempt).
- **#4 (command side):** `weapon` on a lobby player with the default `spawn` arms one life only; only an explicit
  `changed` keeps it.
- **#6:** Powers.Start and PowerEffects.Start each run in their own pcall.
- **#10:** a leaving player clears Spectate on every admin watching them (spec-tested; needs 2 players live).
- **#11:** `changed` writes the power after the equip; `spawn` clears an earlier `changed` gun; the automatic
  re-equip follows `ownLoadoutsAllowed`. The "double equip" never really happened: Powers.Changed is deferred in
  this place.
- **#12, AdminTuning.watchBlasts (weapons session):** one connection per record, dropped on `ChildRemoved`.
  AdminTuning 2575508233 → 3860286867; AdminWeaponPowers 22/0.

Live checksums reported: AdminService 1332876533, PowerEffects 1766566060, weapon 268111374, unweapon 1874739745.

Not changed, with reasons:
- **"A second `respawn me` sent the player to the lobby":** five `respawn me` in a row stayed deployed. Most likely
  the rotation round ended between the two (`_closeRound` sends everyone to the lobby). `live/review/
  repro_playtest.lua` names the caller if it happens again.
- **`fillink 1`:** the Team wire is a number, and the bar and dashboard already send 1. Only a hand-written server
  `Dispatch` with the string "1" is refused.
- **Gating rewards for splats on frozen bots:** not done (optional in the review; the release on leave and the
  600 s cap end the freeze).
- **Outside the dashboard, seen by the review session:** in rotation rounds a respawn or re-deploy does not re-apply
  the player's own loadout (a one-life admin gun stayed after the power cleared). That belongs to the Equip /
  inventory code, not the admin tools. #i (the draft UI in
`StarterGui.UI.Drafts` reaches every client, inert) is left as is: the config is public anyway.

| Script | Checksum before → after |
|---|---|
| `….AdminDashboardController.DashModel` | 1000788615 → 494723129 |
| `….AdminDashboardController.DashView` | 1027493571 → 1817515672 |
| `….AdminDashboardController.HudEntry` | 1148008515 → 716943569 → 302342564 (free slot) |
| `….AdminDashboardController` | 781483551 → 2835916832 → 2741696658 (toast lobby at send) |
| `….Controllers.AdminController` | 1894347458 → 575708884 |
| `ReplicatedStorage.Shared.Config.AdminDashboardConfig` | 841770759 → 3846204843 |
| `….AdminService.Powers` | 1050429017 → 1589911653 |
| `ServerStorage.Tests.Admin.DashboardModel.spec` | 856668584 → 1356673548 (+2 tests) |
| `ServerStorage.Tests.Admin.DashboardView.spec` | 795256087 → 805557323 (+2 tests) |
| `ServerStorage.Tests.Data.AdminRewards.spec` (match area, told) | 1812873709 → 46929711 (fake admins get IsAdmin; +1 test) |

Copies: `before/review_fixes/`, `after/review_fixes/`; pushed with `push_review.lua` (checksum-guarded).
Specs: Admin/Dashboard 33/0, Data/AdminRewards 9/0, Admin 596/0/1, Quests 92/0/1.

## 5. Rollback

- **Client off:** `StarterPlayerScripts.Client.Controllers.AdminDashboardController` attribute `Enabled = false`.
- **Server off:** `AdminDashboardService` attribute `Enabled = false` (no new copies).
- **The bar and every command keep working** with both off.
- **Engine hooks:** each one is a no-op without its power. To remove them, re-apply the `before/` copies listed in the
  four `agents/*/CHANGES.md` files.

## 6. Still owed (needs Studio in front, or a published server)

Updated after the parallel checks (§4a). Done since the build: the open dashboard seen in a running game (Players
page, weapon list, lobby badge), every movement / aim / spectate feel check, real Explosives / One-Shot hits, Big
Ink width (measured), every match tool.

- **One screenshot:** the match HUD's "Admin ]" row in its new slot below "Lobby L" (placed and checked by values;
  Studio wasn't drawing for the picture).
- **Client-only weapon feel:** real trigger pulls with Infinite Ink (gauge full, no reload sound), Rapid Fire 3×
  cadence from the trigger, seeing / hearing the fireball. The server side of each passed.
- **Spectate orbit with a locked mouse** in a match (Studio's virtual mouse can't drive it).
- **Published-server checks:** kick / ban / unban / shutdown run for real only on a published server (Studio
  dry-runs them), a non-admin account must see no badge and `]` must do nothing, and Spectate clearing when the
  watched player leaves (needs 2 players).
- **Outside the admin tools** (seen by the review and match sessions): in rotation rounds a respawn or re-deploy
  doesn't re-apply the player's own loadout, so a one-life admin gun (or `weapon … spawn`) outlasts the next spawn.
  Owner: WeaponService / the Equip frame.
