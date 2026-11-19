# The tester-build plan's items: one entry per thing to fix, polish or add, merged from the 277 audit findings
# (audit/areas/*.json). PLAN.md tables and the page's item board are generated from this file:
#   python3 plan/items.py      -> plan/items.json + plan/tables.md
# Fields: id, sec, kind (fix | polish | add | check), pri (Gate | P1 | P2 | Later), eff (S | M | L),
#         title, what, src (audit ids), vid (video keys), dec (decision ids)
import json, os

SECTIONS = [
    ("gate", "Before the first invite (gate)"),
    ("teach", "Teaching the game"),
    ("tools", "Tester tools and data"),
    ("combat", "Combat, weapons and abilities"),
    ("move", "Movement and controls"),
    ("match", "Match flow and modes"),
    ("ctf", "Capture the Flag"),
    ("hud", "HUD and screens"),
    ("vfx", "VFX"),
    ("sfx", "SFX and music"),
    ("models", "Models"),
    ("anim", "Animation"),
    ("maps", "Maps"),
    ("bots", "Bots"),
    ("perf", "Netcode, performance and stability"),
    ("ip", "IP and outside eyes"),
    ("later", "After the first test"),
]

I = []
def item(id, sec, kind, pri, eff, title, what, src=(), vid=(), dec=()):
    I.append(dict(id=id, sec=sec, kind=kind, pri=pri, eff=eff, title=title, what=what, src=list(src), vid=list(vid), dec=list(dec)))

# ---------------------------------------------------------------- gate
item('G1', 'gate', 'fix', 'Gate', 'S', 'Server size 20 + tester access gate',
     "Set Players.MaxPlayers and PreferredPlayers from 60 to 20 (rounds hold 20; the 21st tester gets 'The round is full' and is stuck). Let only testers in: keep the experience private with a group Playtester role, plus a server check on join (group rank or UserId list) that shows a friendly 'not a tester yet' screen.",
     ['MATCH-1', 'MAPS-1', 'NET-2', 'NOTES-1', 'TESTER-1'], ['fixes', 'flow'], ['D1', 'D2'])
item('G2', 'gate', 'check', 'Gate', 'S', 'Roblox release checklist (Creator Hub settings)',
     "Six settings in Creator Hub on the experience testers use (G18): (1) the Maturity questionnaire is done; (2) Security > Allow Mesh / Image APIs ON, or the paint falls back to a backup look where most ink vanishes; (3) automatic translation OFF for an English test; (4) devices: Computer, Phone and Tablet ON, Console OFF until consoles are in scope (D26; a gamepad on PC needs no setting); (5) private servers and server fill set (G20); (6) voice chat decided (spatial voice is on today and reaches nearby enemies; ★ off, Discord for talk, D39). Also: a description and thumbnail that say 'closed playtest' with the Discord link; HttpEnabled checked (only server code uses it, no player data leaves); every new asset uploaded under the group, proven by an asset-load check on the published server before each session.",
     ['CRITIC-13', 'INK-3', 'CRITIC-10', 'CRITIC-12'], [], ['D26', 'D39'])
item('G3', 'gate', 'check', 'Gate', 'S', 'Freeze and back up the tester build',
     "There is no git repo, and a Rojo / InkSync sync can overwrite Studio-only edits (~/default.project.json maps the WIP code roots to stub files and the Rojo plugin is installed). Before publishing: keep Rojo disconnected, publish and label a place version, take a full script mirror with checksums (the last one, from 10-13, is 150+ scripts behind), pause other sessions' pushes, and publish only from the frozen copy. Every hotfix gets a version note and a diff.",
     ['NOTES-14'], [], [])
item('G4', 'gate', 'fix', 'Gate', 'S', "Hide paid and 'soon' content",
     "The TEST BUNDLE Robux card (your own entry point, 10-08) pops on every join but its product ids are 0. Hide it, the Robux buttons and the lobby chest for testers (one switch). For the test, also hide the HUD's Z 'Rain Cloud SOON' slot and LoadoutSelect's SOON abilities. This reverses GameplayHUDNew D8 (10-16) and LoadoutSelect D2 (10-17) on tester servers only, behind G17. The lobby's 'coming soon' plates stay as you designed them.",
     ['TESTER-2', 'NOTES-2', 'NET-10', 'TESTER-13', 'NOTES-17', 'HUD-6', 'ABIL-9', 'HUD-13'], ['tools', 'fixes'], ['D15', 'D20'])
item('G5', 'gate', 'add', 'Gate', 'S', 'Every tester can use every gun',
     'A fresh profile owns 3 of the 7 weapons (the rest cost 1500-3500 coins; a round pays about 200-500). Add a server-side tester grant that unlocks all guns and both specials for testers without writing permanent ownership.',
     ['WEAPONS-2', 'HUD-10', 'TESTER-8'], [], ['D9'])
item('G6', 'gate', 'add', 'Gate', 'M', 'First-match teaching (minimum)',
     "No in-match prompt teaches squid, swim-to-refill, slide or Super Jump, and the old HOW TO PLAY never opens during normal play. The only teaching today is the 10 s loading-screen tips (some wrong, F13) and the PC-only Settings CONTROLS list. G6 is a heading, not separate work: the minimum is the controls card (U1), the mode splash with the goal (U2), 'your ink' (U3) and the first-match tips (U4).",
     ['MOVE-1', 'HUD-3', 'TESTER-5', 'TESTER-6', 'NOTES-6', 'PARITY-9', 'MATCH-3'], ['teach', 'flow'], ['D16'])
item('G7', 'gate', 'add', 'Gate', 'M', 'In-game Report button + session code',
     "A Report form (F8, Settings, lobby button; reachable on pad and touch): category chips, 1-5 rating, text with a 'don't type personal info' hint, and auto-attached context (build, server code, match id, device, FPS, ping, the repro trail U20). Stored in a DataStore keyed with the UserId (U21); the text goes through Roblox text filtering before the admin dashboard shows it. The thanks toast shows a short report id to quote in Discord. Client errors are forwarded to the server (rate-limited) and attached.",
     ['TESTER-3', 'HUD-9', 'NOTES-7', 'TESTER-10'], ['tools', 'flow'], ['D17'])
item('G8', 'gate', 'add', 'Gate', 'M', 'Telemetry that survives the session',
     "Today the game's own AnalyticsService keeps play data only in server memory, so it is lost when the server closes. Keep: (1) how far each new player gets (join → lobby → first spawn → first splat → first round end); (2) one record per round (mode, map, length, scores, humans, bots, quits, refused deploys); (3) per gun: shots, hits, splats, refused shots; (4) deaths by cause; (5) movement pull-backs; (6) FPS, ping, device, effects level, paint fallback; (7) anti-cheat events. Tag every combat record with attacker and victim kind (human / bot / staff) and input (mouse / pad / touch), so balance can be read humans-only and per device. Send to Creator Hub custom events plus a DataStore summary; mark rounds where an admin power was on.",
     ['TESTER-4', 'MATCH-11', 'WEAPONS-8', 'NET-5', 'BOTS-7', 'INK-11', 'VFX-19', 'MOVE-9', 'CRITIC-14'], [], ['D18'])
item('G9', 'gate', 'check', 'Gate', 'L', 'Smoke tests A-F (live, on the published build)',
     'Many systems passed specs but were never played live. A: core loop on PC (join, deploy, LoadoutSelect, death card, respawn, leave). B: phone + gamepad on every screen that gates play. C: a published session with 2+ real accounts. D: every gun, ability, melee, slide and emote. E: the round-end show on every map. F: the 2026-10-12 netcode fixes, audio listen-through and the remaining owed checks. Checklists in §13. Also: pad B closing the emote wheel must not throw a grenade; B drops a carried flag.',
     ['NOTES-3', 'NOTES-4', 'NOTES-5', 'NOTES-9', 'NOTES-11', 'NOTES-22', 'WEAPONS-1', 'ABIL-1', 'HUD-8', 'NET-1', 'AUDIO-8', 'VFX-5', 'CHAR-7', 'MATCH-12', 'MAPS-9', 'MOVE-10', 'NOTES-10'], [], [])
item('G10', 'gate', 'check', 'Gate', 'M', 'Performance gate: phone, 10v10 server, long session',
     'Never measured: a low-end phone through a full round, server CPU with 20 bots on a live server, a client playing 5-6 rounds back to back. Pass marks: phone ≥ 30 FPS at Medium/Low, server heartbeat ≥ 55, no memory climb across rounds.',
     ['NET-6', 'NET-7', 'MAPS-8', 'INK-6', 'CRITIC-11', 'NOTES-12', 'BOTS-6'], [], ['D2'])
item('G11', 'gate', 'fix', 'Gate', 'S', 'Phone and gamepad can reach everything',
     "Pad players can't open the scoreboard or leave to the lobby; phone players can't leave either (L is keyboard only and the touch HUD hides the Lobby row); pad Start may open Settings and the Roblox menu together. Add SCOREBOARD and LEAVE MATCH rows to the Settings panel (Start opens it on pad, SETTINGS on touch). Don't use D-pad Up: it is gun slot 2 / Super Jump pin 2, and every pad button is taken. Check Start on real Xbox and PlayStation pads.",
     ['MOVE-3', 'HUD-5', 'MATCH-7', 'NOTES-16', 'HUD-16'], ['tools', 'fixes'], [])
item('G12', 'gate', 'fix', 'Gate', 'S', 'Anti-cheat in closed-test mode',
     "On live servers the anti-cheat kicks players it suspects. Its softer steps, Throttle and Ignore, quietly drop a player's actions: an ignored player can't shoot, deploy, respawn early or quit, and nothing says why. For trusted testers: kicks off (log only), keep the suspicion scores and logs, and show a small 'server is limiting your inputs' message whenever it steps in.",
     ['NET-3', 'TESTER-11'], ['tools'], ['D19'])
item('G14', 'gate', 'add', 'Gate', 'M', 'Playtest brief, tester script, run-sheet, kill switches',
     "Nothing says what the test should answer or how a session runs. Write: 4-6 test questions and how each is measured, a 'today's tasks' list (in game: U22), a staff run-sheet (before / during / after), a known-issues list per build, one sheet of live kill switches with how to flip each, a device matrix saying who brings what (low-end Android, iPhone, iPad, Mac trackpad, Xbox and PS pads on PC) with pass bars, and exit criteria for the next phase (e.g. zero softlocks over 3 sessions, phones ≥ 30 FPS, survey fun ≥ 3.5, median session ≥ 40 min).",
     ['CRITIC-1', 'CRITIC-2', 'CRITIC-5'], ['tools'], [])
item('G15', 'gate', 'fix', 'Gate', 'S', "Handle Roblox 'Reset Character'",
     "The game never sets ResetButtonCallback and characters don't auto-load, so Roblox's Reset Character may leave a tester stuck. Grey it out (or make it a normal splat with a respawn). Check it first in Play mode.",
     ['CRITIC-4'], ['fixes'], ['D31'])
item('G16', 'gate', 'fix', 'Gate', 'S', 'Clean leftovers that ship with the place',
     "26 'electronicpingshort' Sounds are saved in SoundService with Playing = true and bypass the volume sliders: delete them and add a spec that SoundService holds no saved Sounds. KoiCrate, Ivory_Squid_Rigged, Ivory_Arsenal_Library and InkBackpack sit unanchored and collidable in Workspace inside Tidewater's bounds: move them to ServerStorage, but first repoint CharacterVisualConfig's Backpack.Source, because the worn backpack is cloned from Workspace.InkBackpack at boot (deleting it would remove every player's backpack).",
     ['AUDIO-1', 'MAPS-16', 'VFX-18', 'CHAR-13'], [], [])
item('G17', 'gate', 'add', 'Gate', 'S', 'One switch for the test-only changes to your earlier picks',
     'Several ★ picks change things you chose: TestingMap 10v10 (10-09), TDM to 100 (10-04), friends on one team (10-05), bots that look like real players (10-03), the 10 s special (10-16), the Z and LoadoutSelect SOON slots (10-16 / 10-17), passives on (10-13), the country on the version line (10-16). Put each behind one TesterBuild attribute read at server start, so the test runs with them and your choices come back with one flip. List each on the kill-switch sheet (G14) with what it reverses and when you decided it.',
     ['REVIEW-owner'], [], [])
item('G18', 'gate', 'add', 'Gate', 'S', "A separate private 'INKWAVE Playtest' experience",
     "Testers play a copy, not WIP. Create a private 'INKWAVE Playtest' experience under the group and publish only the frozen G3 copy into it. WIP stays the dev place, so parallel sessions and your own live checks can keep publishing without reaching testers. DataStores, analytics and Version History are per experience, so tester data stays out of the experience that will go public. Give it what only WIP may use today (audio and image permissions, Mesh / Image APIs) and prove it with the G2 asset-load check.",
     ['REVIEW-gaps', 'CRITIC-13'], [], ['D38'])
item('G19', 'gate', 'add', 'Gate', 'S', 'Tester onboarding pack (before they ever join)',
     "(1) Sign-up: Roblox username, devices, time zone, age 13+. (2) Access: join the group, staff assign the Playtester role (G1 turns away anyone without it). (3) A Discord with #announcements, #bugs, #feedback and the schedule in each time zone. (4) A welcome message: what INKWAVE is, how to join the session server (G20), what to bring, what we collect (reports and gameplay data, no personal data), the rules (no recording or streaming, D22; be kind; use Report and Roblox's own abuse report), what they keep (Playtester title, D21), how to leave the program. (5) Join 10 minutes early and check the PLAYTEST version line.",
     ['REVIEW-gaps'], [], ['D22', 'D39'])
item('G20', 'gate', 'check', 'Gate', 'S', 'Everyone in one server, and back into it after a drop',
     "Check that a private-server link can be made and opened while the experience is private; if not, set server fill to maximum and have testers join the host. Staff take 3 of the 20 slots, so invite at most 17 testers per server. Kill a phone app mid-round and rejoin: the tester must land in the same server with team and loadout back (the profile lock must release). After a hotfix, check 'Migrate to latest update' keeps the group together. Decide whether the experience stays open between sessions; if it does, mark those rounds 'unsupervised' in telemetry.",
     ['REVIEW-gaps'], [], [])
item('G21', 'gate', 'check', 'Gate', 'S', "A rollback that can't lock testers out",
     "An older server kicks any player whose profile a newer build saved, so restoring an older version after a profile schema bump would kick every tester. During the test window: no schema bump in a hotfix; if one can't be avoided, ship it alone before a session and never roll back past it. Keep a build ledger (place version → frozen copy → schema version → known issues), write the rollback steps in the run-sheet (Version History → restore → migrate servers → announce) and rehearse them once in T4 with two accounts.",
     ['REVIEW-gaps', 'NET-9'], [], ['D37'])

# ---------------------------------------------------------------- teach
item('U1', 'teach', 'add', 'Gate', 'M', 'Controls card on first deploy',
     "A device-aware card (PC / gamepad / touch tabs, 6 rows: move, shoot, zoom, swim & refill, grenade, special) with LET'S GO, shown on the first deploy and re-openable from Settings. Reuse the unreachable HOW TO PLAY tips, rewritten for today's game.",
     ['TESTER-5', 'HUD-3', 'PARITY-9', 'NOTES-6'], ['teach', 'flow'], ['D16'])
item('F2', 'teach', 'fix', 'P1', 'S', "CTF score cards say 'Captures'; the goal comes from the splash",
     "The HUD shows no mode or goal line by your GameplayHUDNew D16 choice (10-16: 'drop it'), so testers who deploy mid-round must be told another way: the U2 splash names the mode and goal on every deploy and round intro, and the map (M) names the mode. In CTF the two score cards (labelled 'Points') should say 'Captures'. An always-on 'TDM · First to 50' line under the clock is D16's option B (D40): only if the first session shows testers still miss the goal, and hidden while the last-10-s countdown ring shows.",
     ['HUD-1'], ['teach', 'fixes'], ['D40'])
item('U2', 'teach', 'add', 'Gate', 'S', 'Mode splash on deploy and at each round intro',
     "Humans always deploy into a running round, so the Intro's READY / GO only reaches bots. A 2.5 s splash: 'TEAM DEATHMATCH — first team to 50 splats' / 'CAPTURE THE FLAG — steal their flag, bring it home'.",
     ['TESTER-6', 'MATCH-3'], ['flow', 'teach'], [])
item('U3', 'teach', 'add', 'Gate', 'S', "'Your ink' banner",
     "Team colours change every match. Show 'YOUR INK: LIME' with a swatch at deploy, inside the U2 splash. No extra swatch on the HUD: the crosshair gauge (team ink since 10-12) and your Points splat (since 10-16) already carry it.",
     ['INK-5', 'VFX-12'], ['teach', 'flow'], ['D27'])
item('U4', 'teach', 'add', 'Gate', 'S', 'Contextual tips (first matches)',
     "Once per session each, small, beside the crosshair gauge (not top-centre: that slot is your countdown and call-outs, 10-07): refill ('Hold SHIFT in your ink to refill', the first time ink runs low without a swim, never again once the player has refilled by swimming, so it is not the LOW INK text you removed on 10-12), enemy ink, first special ready (what X does), first grenade, slide, Super Jump (M), CTF carrier rules. Device keycaps from KeyHints.",
     ['HUD-7', 'INK-13', 'ABIL-6', 'MOVE-1'], ['teach', 'flow'], [])
item('U5', 'teach', 'polish', 'P1', 'S', 'G slot greys out when ink is short',
     "The G slot looks ready with under 50 ink (the grenade's cost) and the throw is refused silently. Grey the G icon and drain its liquid while ink is short, with no text (your 10-11 rule: greys out when unaffordable, no notice; you removed the LOW INK text on 10-12), and play the existing low-ink cue on a refused throw (S10). The crosshair gauge stays the magazine (your 10-07 ask) and the round count stays off (10-07); refilling is taught by U4. A tank meter or shot dots would undo those choices: only if you ask.",
     ['WEAPONS-7', 'ABIL-8', 'WEAPONS-18'], ['teach', 'abilities'], [])
item('U6', 'teach', 'polish', 'P1', 'S', 'Squid and Slide taught without new HUD caps',
     "The key bar shows Score, Melee, Emote and Menu only, by your GameplayHUDNew D14 choice (10-16: Slide, Inspect, Reload and Lobby work with no hint). Keep the bar as drawn. Squid (Shift / LT) and Slide (C / LB) are rows on the controls card (U1) and one-time tips (U4); a refused slide plays a soft deny tick. Squid / Slide caps on the HUD are D14's option B: only if you choose it after the first session.",
     ['MOVE-1', 'ABIL-5'], ['teach'], ['D16'])

# ---------------------------------------------------------------- tools
item('G13', 'tools', 'fix', 'P1', 'S', 'Separate save store for the test',
     "Live servers write 'InkwaveProfiles' (profiles plus the crate / skin serial counters) and 'InkwaveRanked' (ratings and a leaderboard). Tester coins, levels, quests, serials and ranks would carry into launch. Point both store names at playtest stores (one switch) and decide what testers keep (a Playtester title). With a separate playtest experience (G18) nothing carries over anyway; keep the switch as a guard.",
     ['TESTER-9'], [], ['D21'])
item('U13', 'tools', 'add', 'P1', 'S', "Build line with server code and FPS; 'Show FPS' works",
     "The version line becomes 'v938 · PLAYTEST · srv a1b2c3 · match 0417 · 58 FPS · 42 ms'. It drops the country you kept in GameplayHUDNew D13 (10-16), on tester servers only, because testers' shared screenshots would show where each tester is. Wire the dead 'Show FPS' setting.",
     ['NET-11', 'TESTER-7', 'HUD-9'], ['tools'], [])
item('U16', 'tools', 'add', 'P1', 'S', 'One-tap match rating',
     "'How was that match?' with 5 ink faces on the results screen; the score goes to telemetry with mode, map, result and K/D; 'tell us more' opens the Report form.",
     ['TESTER-17'], ['tools', 'flow'], [])
item('U17', 'tools', 'add', 'P1', 'S', "Known issues & what's new card",
     'A lobby card (and Settings > About) per build: 3-5 known issues and what changed; the announce banner for hotfixes.',
     ['CRITIC-2'], ['tools', 'flow'], [])
item('U18', 'tools', 'add', 'P2', 'S', 'PLAYTEST watermark on loading and lobby',
     "A small 'PLAYTEST · v938' label so every screenshot and clip carries the build.",
     ['TESTER-15'], ['flow'], [])
item('U19', 'tools', 'add', 'P1', 'M', 'Admin dashboard: Playtest page',
     "Feedback inbox, per-player FPS / ping / device, server health, kill switches (Slide, Melee, specials, bots difficulty), 'grant all guns', bot count.",
     ['TESTER-16', 'CRITIC-5', 'BOTS-3'], ['tools'], [])
item('U20', 'tools', 'add', 'P1', 'S', 'Repro trail on every report',
     "Each server keeps a trail of notable events for the current match: deploys, splats (killer, victim, weapon, distance), ability and Super Jump use, flag events, anti-cheat actions, admin commands and server script errors (needs a server error hook; none exists). When a Report is filed, save the last ~3 minutes of it with the report. Add a triage template (build · report id · device · steps · expected · actual · how often) and a 'rebuild it in Studio' line naming the admin commands (map / mode / give / team) that recreate the moment.",
     ['REVIEW-gaps'], [], [])
item('U21', 'tools', 'add', 'P1', 'S', 'Tester data: delete on request, wipe on schedule',
     "The test creates stores tied to Roblox users (playtest profiles, reports, telemetry, repro trails). Key every record with the UserId so one script can delete a player's data while they are offline, to answer Roblox's Right to Erasure requests in time. Put a retention line in the brief (e.g. wipe the playtest stores 90 days after the test, keeping only the Playtester title).",
     ['REVIEW-gaps'], [], [])
item('U22', 'tools', 'add', 'P1', 'M', "'Today's tasks' checklist in game",
     "The tester script exists only on paper. Show it as a 'Today's tasks' card in the lobby and in Settings (reachable on pad and phone), ticked by the server from G8's events: deployed, guns tried (n/7), both specials used, a CTF round, the flag carried, a Super Jump, left with Lobby, a report sent, a match rated. Reuse the quest counting and toast; pay no coins. Leave refilling out so test question 1 still measures the teaching. Send completion to telemetry, so 'no Sniper complaints' can be told from 'nobody fired the Sniper'.",
     ['REVIEW-gaps'], [], [])
item('U23', 'tools', 'add', 'P1', 'S', 'Session export and one-page readout',
     "One script, run in Studio on the playtest experience, dumps the session's reports, round records, funnel and repro trails as JSON into reference/tester_build/sessions/<date>/ and fills a one-page readout: the test questions with their numbers, funnel drop-offs, FPS by device, top reports by category, survey results, bugs triaged.",
     ['REVIEW-gaps'], [], [])
item('U15', 'tools', 'add', 'P1', 'S', 'Connection notices',
     "'Connection unstable' toast when ping or loss spikes, and the anti-cheat 'limiting your inputs' notice (G12).",
     ['NET-3'], ['tools'], [])

# ---------------------------------------------------------------- combat
item('C1', 'combat', 'polish', 'P1', 'S', 'Fix the weapon balance outliers',
     "Three guns are out of line. (1) Shotgun: always needs 2 shots to splat (128 body / 192 head per shot against 200 HP), so the free AK beats it even point-blank. (2) AK, Pistol and Burst Rifle: no damage drop-off with distance; a Burst Rifle head burst (3 × 70) splats in 0.14 s, realistically out to 60-100 studs (rounds fly straight to 77 studs, then drop; bots don't aim for heads). (3) RPG: a direct hit always splats and it fires again every ~2.2 s, which matters because G5 gives every tester the RPG. Tune these three before testers, leave the rest and measure against the role sheet (C7).",
     ['WEAPONS-3', 'WEAPONS-4', 'WEAPONS-5'], [], ['D12', 'D13'])
item('C2', 'combat', 'polish', 'P1', 'S', 'Special pacing',
     "Every player and bot gets a one-shot Tidal Slam about every 11 s: the 10 s use lock is your GameplayHUDNew D9 pick (10-16). For the test, lengthen it to 30 s (★, one config value, back after the session, G17) or keep your 10 s and take away the slam's instant kill. A paint-charged gauge is not offered: it would undo your 10-07 rule that specials unlock only by waiting out the countdown.",
     ['ABIL-3'], [], ['D10'])
item('C3', 'combat', 'polish', 'P1', 'S', 'Quick melee: reach, swing, sound',
     'Reach 2.6 studs with a 0.25 s wind-up (your GameplayNew D7 pick, 10-14) probably misses moving targets: a guess until the melee-on-a-bot check in G9. The angles were never tuned by eye, the swing borrows the roller flick sound and there is no swing arc. Proposed: reach ~5 studs with a small lunge, an ink swing arc (V9), its own swing / hit sounds.',
     ['MOVE-7', 'ABIL-10', 'VFX-11', 'NOTES-8'], ['abilities'], ['D14'])
item('C4', 'combat', 'polish', 'P1', 'S', 'Finish the slide',
     "Silent, other players don't see the pose, refusals are silent, and nothing teaches it. Add a skid sound (S3), a replicated pose (AN3) and skid trail (V16), a soft deny tick on a refused slide, and teach it through U1 / U4. No C cap on the HUD (your GameplayHUDNew D14).",
     ['MOVE-6', 'ABIL-4', 'ABIL-5', 'ABIL-14', 'CHAR-2', 'AUDIO-4'], ['abilities', 'anim'], [])
item('F1', 'combat', 'fix', 'P1', 'S', 'Ghost grenade during the cooldown',
     'Pressing G during the 10 s cooldown shows the arc, plays the throw and the grenade vanishes (the server refuses it). Refuse on the client too: shake the slot, show the seconds left, no throw.',
     ['ABIL-2'], ['fixes'], [])
item('C5', 'combat', 'add', 'P2', 'S', 'Predicted hit tick at high ping (option)',
     'Ticks wait a full round trip. A light predicted tick on a predicted body impact, then the confirmed sound and number.',
     ['WEAPONS-13'], [], ['D36'])
item('C6', 'combat', 'polish', 'P2', 'S', 'Ability slots tell the truth',
     "X looks ready while the special is running; touch SPECIAL / BOMB buttons don't show cooldowns; passives are invisible in the match.",
     ['ABIL-12', 'ABIL-13', 'ABIL-16'], [], [])
item('C7', 'combat', 'add', 'P1', 'S', 'Weapon role sheet with target time-to-splat',
     "One row per gun: role (close / mid / long / utility), the range it should win at, the intended time-to-splat there, and today's number (200 HP, regen 44 HP/s after 1.3 s). Today: AK 0.5 s out to ~109 studs, Shotgun 2 shots (0.6 s) inside 13 studs, Burst head burst 0.14 s, Sniper 120 body / 210 head, RPG 150 direct. First answer the pace question (D13): is a 0.5 s AK splat with a 1.3 s regen the speed newcomers should meet? After each session, compare humans-only numbers by gun and distance (G8) with the targets.",
     ['REVIEW-gaps'], [], ['D13'])
item('F8', 'combat', 'fix', 'P2', 'S', 'Lobby loadout shows the special as 5 s',
     'WeaponsModel / LoadoutModel read the 5 s spawn lock, not the 10 s use lock.',
     ['NOTES-19'], [], [])

# ---------------------------------------------------------------- move
item('M1', 'move', 'polish', 'P1', 'S', 'Phone: swim-jump with one thumb',
     'Holding SQUID and jumping need the same thumb, so swim jumps are lost. Toggle Squid ON by default on phones (or count a quick release + jump).',
     ['MOVE-4'], [], ['D29'])
item('M2', 'move', 'polish', 'P1', 'S', 'PC: a second squid key',
     'Shift can open Windows Sticky Keys mid-fight. Add Q as a second default squid key (free since the HUD input change).',
     ['MOVE-5'], [], ['D29'])
item('M3', 'move', 'add', 'P1', 'S', "'Screen effects' comfort toggle",
     "Reduce Motion is ignored game-wide (your 10-12 choice, after asking for the full death animation live). Add our own 'Screen effects' toggle, OFF by default so everyone gets the full motion you chose, that calms FOV pulses, speed lines, kill flash, splat wipes and screen goo for players who turn it on. Camera Shake stays its own slider.",
     ['MOVE-8', 'CRITIC-8'], [], ['D30'])
item('M4', 'move', 'add', 'P1', 'M', 'Controller rumble and phone haptics',
     'HapticService is never used. Light tick per shot (stronger for shotgun / sniper / RPG), hit taken scaled by damage, kill double-pulse, splatted. Setting row to turn it off.',
     ['CRITIC-6'], [], ['D35'])
item('M5', 'move', 'polish', 'P2', 'S', 'Gamepad FPS preset',
     "On pad, LT is squid and zoom is an L3 click. Offer an 'FPS' preset (LT zoom, B / L3 squid).",
     ['WEAPONS-15'], [], ['D29'])
item('M6', 'move', 'polish', 'P2', 'S', 'Close camera fades your own character; stale control labels',
     'Nothing fades the local character when the lens is pushed in; fix stale control text.',
     ['MOVE-12', 'MOVE-13'], [], [])

# ---------------------------------------------------------------- match
item('K1', 'match', 'polish', 'P1', 'S', 'Tester round length',
     'Rounds are 10 min (+ ~45 s between); three rounds take 35-45 min. Tester rounds: 5 min, TDM first to 50, CTF first to 3, 30 s sudden death. TDM 100 is your 10-04 pick (you cut 500 → 250 → 100 because rounds ran to the clock); 50 keeps that reasoning at half the time, on tester servers only (G17).',
     ['MATCH-2'], [], ['D5'])
item('K2', 'match', 'add', 'P1', 'M', "Lobby 'now playing' card",
     "From the lobby you can't see what you would join. Card: mode, map, time left, score, humans + bots per team, and 'next round in N s' during results / vote / loading, with a 'round ready' ping. SPAWN itself stays pressable with no NEXT ROUND state (your 10-12 rule).",
     ['MATCH-4'], ['flow'], [])
item('K3', 'match', 'polish', 'P1', 'M', 'Stay in the action between rounds',
     "Everyone is sent to the lobby after each round, so the room trickles back. A SPAWN press during results, vote or loading already queues and deploys when the next round opens (live since 10-12; re-check after the 10-18 LoadoutSelect change). New: keep last round's players queued for the next round automatically (D6).",
     ['MATCH-5'], ['flow'], ['D6'])
item('F3', 'match', 'add', 'P1', 'S', 'A PvP team split for tester servers',
     'The friends-first team pick (your 10-05 request: friends who join together stay on one team) puts every tester who joined through the host on one side against bots. A per-server switch that splits humans evenly with bots filling, on for tester sessions only (G17); friends-first stays the default everywhere else.',
     ['CRITIC-3'], ['fixes'], ['D7'])
item('K5', 'match', 'polish', 'P2', 'S', 'A personal result for everyone',
     "Players outside the top 5 never see their own rank, K/D/A or a plain YOU WIN / YOU LOSE. Add a 'You' line to the results.",
     ['MATCH-17'], ['flow'], [])
item('F11', 'match', 'fix', 'P2', 'S', 'Leaving mid-round forfeits all rewards',
     "A QUIT MATCH pays nothing, even after 9 minutes. Pay for time played (★), or add a one-line 'leaving forfeits this round's rewards' note on the Lobby row. No confirm press: you made L one press on 10-11.",
     ['MATCH-6'], [], ['D6'])
item('K4', 'match', 'add', 'P2', 'S', 'AFK handling',
     "No idle detection: an idle tester holds a slot and feeds splats. 'Still there?' after 60-90 s, then back to the lobby.",
     ['MATCH-15'], [], [])
item('F5', 'match', 'fix', 'P2', 'S', 'Spawn ring has 4 slots for teams of 5-10',
     'Combatants spawn on the same point. Raise RingSlots to 10 or add a second ring.',
     ['MATCH-16'], [], [])
item('F6', 'match', 'fix', 'P2', 'S', "Lobby menus close when someone else's round ends",
     'Results close every lobby menu for every client; gate it on having been deployed.',
     ['MATCH-18'], [], [])
item('F13', 'match', 'fix', 'P1', 'S', 'Tips and labels that are wrong today',
     "The loading-screen tips are wrong in three lists (Onboarding.TIPS, which the loading screen shows after ~6 s, the V2 defaults, and the V1 screen): 'Inking fills your special gauge' / 'your special charges as you ink' (it is a 5 s / 10 s lock now), 'the team with the most turf wins' (no Turf War) and 'THROW A BOMB'. TDM and CTF are labelled '4v4' (rounds are 5v5 or 10v10). Two loadout blurbs are wrong: the Pistol says 'Three hits' (it needs 7 body or 4 head hits) and the Burst Rifle says 'Land a full burst to splat' (only a full head burst splats).",
     ['PARITY-6', 'MATCH-20', 'PARITY-10'], ['fixes'], [])

# ---------------------------------------------------------------- ctf
item('Q1', 'ctf', 'add', 'P1', 'M', 'A real flag that rides on the carrier',
     'The flag is a server grey-box (pole + neon block) that follows the server copy of the carrier, so it probably lags and clips the backpack. A client-drawn flag model (waving banner in team ink) on the puppet, plus a stand and capture ring.',
     ['MATCH-9', 'VFX-2', 'CHAR-5'], ['ctf', 'models'], [])
item('Q2', 'ctf', 'add', 'P1', 'M', 'Flag markers, off-screen arrows, status strip',
     'Nothing shows where the flags are or who has them. World markers (TAKE / HOME / DEFEND / ESCORT), edge arrows with distance, and a flag status strip by the score with the dropped-flag return timer.',
     ['MATCH-8', 'HUD-2'], ['ctf'], [])
item('Q3', 'ctf', 'add', 'P1', 'S', 'Flag event VFX',
     'Pickup ink burst, carrier trail, dropped-flag beacon with a shrinking ring, capture explosion.',
     ['VFX-2', 'MATCH-9'], ['ctf'], [])
item('Q4', 'ctf', 'polish', 'P1', 'S', 'Explain the carrier rules',
     "Swimming, squid-jumping or Super Jumping drops the flag (and you can't retake it for 1.5 s): a carrier banner says so.",
     ['MATCH-10'], ['ctf'], [])
item('Q5', 'ctf', 'polish', 'P1', 'S', 'Good-news vs bad-news flag sounds',
     "Both teams hear the same 'Alert' and the same cymbal. Our pickup = bright chime; their pickup of our flag = alarm.",
     ['AUDIO-6'], ['ctf', 'sfx_match'], [])

# ---------------------------------------------------------------- hud
item('U7', 'hud', 'add', 'P1', 'S', 'Teammate markers (chevron)',
     "Visible teammates have no outline and no name; bodies are random outfits. A small team-ink chevron over visible teammates, fading with distance and hidden in squid form. No plain name: Titles D3 (10-12) keeps overhead names for players with a title, and a hurt teammate already shows their name on the bar (your 10-10 'only when hurt').",
     ['HUD-15', 'CHAR-4'], [], ['D28'])
item('U8', 'hud', 'add', 'P1', 'M', "BOT tags; no friends' faces on bots",
     "Bots have made-up usernames and wear real users' and testers' friends' avatars and headshots, with no marker: your 10-03 request that bots look like real players. On tester servers only (G17): a BOT chip on the roster, kill feed, TAB board and death card, and friends' avatars off, so feedback on difficulty isn't skewed and no tester sees a friend's face on a bot. Realistic names and random avatars stay.",
     ['BOTS-1', 'CHAR-16'], ['tools'], ['D8'])
item('U9', 'hud', 'polish', 'P2', 'S', 'Calmer respawn screen',
     'At 0.76 s after a splat the loadout picker opens over the death card, killer cam and countdown. Let the card land first; slide the picker in at ~2 s.',
     ['HUD-12'], ['fixes'], ['D34'])
item('U10', 'hud', 'polish', 'P2', 'S', 'LoadoutSelect touch-ups',
     "Its join hint sits on the lobby's bottom bar and Back touches the coin counter; the SOON abilities reuse the real specials' icons.",
     ['HUD-14', 'HUD-13'], [], [])
item('U11', 'hud', 'polish', 'P2', 'M', 'Phone HUD top bar',
     'On phones the full desktop roster (12 cards), both Points splats, kill feed and coin feed stay at desktop size. A compact phone top bar.',
     ['HUD-17'], [], [])
item('U12', 'hud', 'add', 'P2', 'S', 'Kill feed marks headshots',
     'EliminationEvent.Headshot exists but the feed never shows it.',
     ['WEAPONS-14'], [], [])
item('U14', 'hud', 'add', 'P2', 'M', 'Map vote cards with a picture and the mode',
     'Vote slots show only the map name.',
     ['MAPS-11'], [], [])
item('F7', 'hud', 'fix', 'P2', 'S', 'HUD binder does work every frame',
     'stepAbilities requires two configs every frame; a broken stage warns every frame.',
     ['HUD-18'], [], [])

# ---------------------------------------------------------------- vfx
item('V1', 'vfx', 'add', 'P1', 'M', 'Telegraphs for the specials',
     'Tidal Slam: armor glow while rising, a danger ring where it will land, shake only on impact. Ink Tempest: a dashed rain zone on the ground before rain falls.',
     ['VFX-1', 'ABIL-7', 'VFX-6'], ['abilities'], ['D11'])
item('V2', 'vfx', 'add', 'P1', 'S', 'Enemy ink at your feet',
     'Standing in enemy ink shows only your own HUD border. Steam, hissing bubbles and sticky strands at the feet, seen by everyone.',
     ['INK-4', 'VFX-8'], ['world'], [])
item('V3', 'vfx', 'add', 'P2', 'S', 'Headshot pop',
     'A head hit plays the same HitSpark as a body hit. Gold star pop with white-cored sparks at the head.',
     ['VFX-9', 'WEAPONS-14'], ['combat'], [])
item('V4', 'vfx', 'add', 'P2', 'S', 'Multi-splat escalation',
     'Double / Triple splats look like single kills. The edge flash and punch grow with the chain, with a stinger (S4). Screen-only, no new slime on the HUD; you have been trimming added effects (GameplayHUDNew, 10-16), so this is shown in a clip to ask before building.',
     ['VFX-14'], ['combat'], [])
item('V5', 'vfx', 'add', 'P1', 'S', 'Jump pads that look like jump pads',
     'A pad launch is the normal jump. Idle shimmer, an upward geyser on launch, a faint landing arc.',
     ['VFX-10', 'MAPS-10', 'NOTES-15', 'MOVE-11'], ['world'], [])
item('V6', 'vfx', 'polish', 'P1', 'M', 'Readable base force fields',
     "All panels are the same white for both teams, and nothing reacts when a shot dies on one or an enemy bumps into it. Add a team tint, a hit ripple, and a bump zap with an 'Enemy base' toast (S19). Re-upload the stripe texture (120664693107851) under the group: it is another account's upload and refused anonymous access in the live audit, so live testers may see no stripes.",
     ['MAPS-5', 'VFX-13'], ['world'], [])
item('V7', 'vfx', 'add', 'P2', 'S', 'Water splash for sea falls',
     "A fall into Tidewater's sea plays the normal goo burst; rounds into water play nothing.",
     ['VFX-15'], ['world'], [])
item('V8', 'vfx', 'add', 'P2', 'S', 'Fresh-ink glint',
     'Ink is flat; PLAN §4.2 promised a short glint on fresh splats.',
     ['INK-12'], ['world'], [])
item('V10', 'vfx', 'add', 'P2', 'S', 'Hit-stop and near-miss whiz',
     'A 40-70 ms hold on melee and slam hits; a whiz streak and crack when a round passes close.',
     ['CRITIC-7'], ['combat'], [])
item('V11', 'vfx', 'polish', 'P2', 'S', "Keep the killer's view clear of point-blank goo",
     "CameraSafe is only on for the victim; shotgun and melee kills throw goo across the killer's view.",
     ['VFX-16'], ['combat'], [])
item('V12', 'vfx', 'add', 'P2', 'S', 'Team-tinted spawn pads',
     "Spawn pads are dark slabs; nothing says 'your base'.",
     ['MAPS-14'], ['world'], [])
item('V9', 'vfx', 'add', 'P1', 'S', 'Melee swing arc',
     'The swing has no arc or streak (part of C3): a short ink-coloured ribbon, then the existing smack splat on a hit.',
     ['VFX-11'], ['abilities'], [])
item('V13', 'vfx', 'add', 'P2', 'S', 'Hurt drips on damaged characters',
     'A hurt enemy shows only its health bar; a few ink drips make damage readable at a glance.',
     ['VFX-14'], ['combat'], [])
item('V16', 'vfx', 'add', 'P1', 'S', 'Slide skid trail others can see',
     'Part of C4: a short ink skid trail on remote slides, not only your own speed lines.',
     ['CHAR-2', 'ABIL-14'], ['abilities'], [])
item('V17', 'vfx', 'fix', 'P2', 'S', 'Backpack special-ready glow + low-ink blink',
     'The worn backpack never lights up when the special is ready (the glow is on the hidden code-built tank), and there is no low-ink blink.',
     ['CHAR-9'], [], [])
item('F10', 'vfx', 'fix', 'P2', 'S', 'Double shakes',
     'Grenade explosions shake twice (recipe + SubSpecialController); the slam boom, blur and shake fire at the start of the fall, mid-air.',
     ['VFX-6', 'VFX-7'], ['abilities'], [])
item('V14', 'vfx', 'polish', 'P1', 'S', 'Pre-warm VFX pools',
     'The first big burst creates ~290 parts and can hitch. Warm ShotVfx and Particles while the round loads.',
     ['VFX-4'], [], [])
item('V15', 'vfx', 'polish', 'P1', 'M', 'Phones default to Low VFX + FPS governor',
     'Automatic quality falls back to Medium on phones; no frame-time downgrade.',
     ['VFX-3', 'INK-10'], [], ['D33'])

# ---------------------------------------------------------------- sfx
item('S1', 'sfx', 'polish', 'P1', 'M', 'Each gun sounds like itself',
     'AK and Burst share one pop, Pistol and Shotgun share another, the Sniper is a water hose. Per-gun shot and equip sounds.',
     ['WEAPONS-6', 'AUDIO-2'], ['sfx_guns'], ['D23'])
item('S2', 'sfx', 'polish', 'P1', 'S', 'Stronger hit, headshot and kill sounds + combo climb',
     'The hit tick is a ping-pong sample, the headshot the same at 1.55x, the kill a balloon pop; the planned +1.5-semitone climb was never built.',
     ['AUDIO-3'], ['sfx_guns', 'combat'], [])
item('S3', 'sfx', 'add', 'P1', 'S', 'Slide sound',
     'Silent today (part of C4).',
     ['AUDIO-4'], ['sfx_match', 'abilities'], [])
item('S4', 'sfx', 'add', 'P1', 'S', 'Kill-feat stingers',
     'Double / Triple Splat banners are silent; a triple sounds like three singles.',
     ['AUDIO-5', 'HUD-11'], ['sfx_match', 'combat'], [])
item('S5', 'sfx', 'polish', 'P1', 'S', 'Flag sounds: ours vs theirs',
     'The sound side of Q5.',
     ['AUDIO-6'], ['sfx_match', 'ctf'], [])
item('S6', 'sfx', 'add', 'P1', 'M', 'Real music: lobby, battle, final minute, results',
     'The lobby is the battle track slowed; the 17.5 s end show runs on silence; the final-minute switch lands mid-phrase. Pick tracks; switch on the bar with a riser.',
     ['AUDIO-7', 'AUDIO-18', 'MATCH-19', 'PARITY-18'], ['sfx_match'], ['D24'])
item('S7', 'sfx', 'add', 'P2', 'S', 'Quest-complete sting',
     'The Quest Completed toast plays no sound of its own.',
     ['AUDIO-11'], [], [])
item('S8', 'sfx', 'add', 'P2', 'S', "'30 seconds left' has a sound",
     'Only the 1-minute call-out has audio.',
     ['AUDIO-9'], ['sfx_match'], [])
item('S9', 'sfx', 'polish', 'P1', 'M', 'Grenade and rocket you can hear',
     'BombBeep is defined but never played, and rockets and grenades are silent in flight. Add a soft wet fuse tick that speeds up (you rejected a harsh beep before) and a positional flight hiss. A bounce sound already plays; restyle it only if it reads wrong.',
     ['WEAPONS-11', 'AUDIO-10', 'AUDIO-13', 'WEAPONS-16'], ['sfx_guns', 'abilities'], [])
item('S10', 'sfx', 'add', 'P1', 'S', 'Ready pings and refusal sounds',
     'The grenade cooldown ending is silent and there is no low-ink refusal sound; only the special has a ready cue.',
     ['AUDIO-11', 'ABIL-15', 'HUD-11'], ['sfx_match', 'abilities'], [])
item('S11', 'sfx', 'polish', 'P2', 'S', 'Jump pad sound',
     'A pad launch plays the small jump pop.',
     ['AUDIO-12'], ['sfx_match', 'world'], [])
item('S12', 'sfx', 'add', 'P2', 'M', 'Map ambience and light reverb',
     'Between fights the match is silent apart from music.',
     ['AUDIO-14', 'MAPS-15'], ['sfx_match'], [])
item('S13', 'sfx', 'add', 'P2', 'S', 'Low-health heartbeat + muffle',
     "Nothing tells you by ear you're nearly splatted.",
     ['AUDIO-15'], ['sfx_match', 'combat'], [])
item('S14', 'sfx', 'add', 'P1', 'S', 'Emote and emote-wheel sounds',
     "The emote wheel is silent, and a pick made while moving, in the air or within 1 s of the last emote closes the wheel and does nothing. On a refused pick, shake the option and show 'Stand still to emote'; add the existing UI open / click / confirm cues and per-emote sounds.",
     ['AUDIO-16', 'ABIL-11', 'CHAR-14'], ['sfx_match'], [])
item('S15', 'sfx', 'add', 'Later', 'M', 'Announcer voice (optional)',
     'Every call-out is a music hit or a tick.',
     ['AUDIO-19'], ['sfx_match'], ['D25'])
item('S16', 'sfx', 'polish', 'P2', 'S', 'Enemy-ink squelch',
     'Enemy-ink steps are own-ink steps at a lower pitch.',
     ['INK-9'], ['sfx_match', 'world'], [])
item('S17', 'sfx', 'add', 'P2', 'S', 'Zoom, top-up and dry-fire sounds',
     'No zoom in/out or top-up sound.',
     ['WEAPONS-16'], ['sfx_guns'], [])
item('S18', 'sfx', 'polish', 'P1', 'S', 'Reloads per gun class + remote reloads',
     "One pump + click for every gun; other players' reloads are silent.",
     ['WEAPONS-6', 'CHAR-1'], ['sfx_guns'], [])
item('S19', 'sfx', 'add', 'P2', 'S', 'Force-field bump / shot-blocked zap',
     'Nothing sounds when a shot dies on a base panel or an enemy bumps into it (with V6).',
     ['MAPS-5'], ['world'], [])
item('S20', 'sfx', 'add', 'Later', 'S', 'Crate show sounds (lobby)',
     'The crate drop / open / reveal is silent.',
     ['AUDIO-20'], [], [])
item('S21', 'sfx', 'add', 'P2', 'S', 'Near-miss whiz',
     'The sound side of V10.',
     ['CRITIC-7'], ['combat'], [])
item('S22', 'sfx', 'polish', 'P2', 'S', 'UI kit sounds',
     "Hover, click, confirm, back, error, panel open are library placeholders. Also check the lobby walker's default Roblox footsteps, which bypass the volume sliders.",
     ['AUDIO-17'], ['sfx_match'], [])

# ---------------------------------------------------------------- models
item('MD1', 'models', 'add', 'P1', 'M', 'CTF flag + stand',
     'See Q1.',
     ['MATCH-9'], ['models', 'ctf'], [])
item('MD2', 'models', 'add', 'P2', 'S', 'Readable jump pad',
     'Today a cyan part with a Beam.',
     ['MAPS-10'], ['models'], [])
item('MD3', 'models', 'add', 'P2', 'S', 'Team spawn pad',
     'Today dark slabs (invisible on TestingMap).',
     ['MAPS-14'], ['models'], [])
item('MD4', 'models', 'add', 'P2', 'S', 'Base gate panel with team trim',
     'Today white ForceField parts.',
     ['MAPS-5'], ['models'], [])
item('MD5', 'models', 'add', 'P2', 'S', 'Ink Tempest canister',
     'Placeholder today.',
     ['ABIL-17'], ['models'], [])
item('MD6', 'models', 'add', 'Later', 'S', 'Practice dummy',
     'Only if a practice area is chosen (D16).',
     ['TESTER'], ['models'], ['D16'])
item('MD7', 'models', 'check', 'Later', 'S', 'Goo form (decision preview, not a plan item)',
     'An IP-safe alternative silhouette to the squid form, shown only to help decide D22 / I3.',
     ['PARITY-3', 'CHAR-6'], ['models'], ['D22'])
item('MD8', 'models', 'polish', 'P2', 'M', 'Grip.Support on every gun + per-gun holds',
     'No gun has a support attachment; the RPG is carried like the AK. Plus a clipping pass (inspect behind the tank, barrels through walls, long hair and capes).',
     ['CHAR-11', 'CHAR-12'], [], [])

# ---------------------------------------------------------------- anim
item('AN1', 'anim', 'add', 'P1', 'M', 'Third-person reload (local + remote)',
     "Other players' characters show no reload pose; reloads happen every few seconds and nobody else can see them. Also covers the sound of other players reloading (S18).",
     ['CHAR-1', 'WEAPONS-10'], ['anim'], [])
item('AN2', 'anim', 'add', 'P2', 'S', 'Weapon draw on switch',
     'The model swaps with no motion; the Showroom already has a 0.6 s Draw.',
     ['CHAR-10'], ['anim'], [])
item('AN3', 'anim', 'fix', 'P1', 'S', 'Others see your slide',
     'Part of C4.',
     ['CHAR-2'], ['anim'], [])
item('AN4', 'anim', 'polish', 'P2', 'S', 'Flag-carry pose',
     'Partial today.',
     ['CHAR-5'], ['anim'], [])
item('AN5', 'anim', 'polish', 'P2', 'S', 'Directional hit flinch',
     'Every hit knocks the body straight back.',
     ['CHAR-8'], ['anim'], [])
item('AN6', 'anim', 'add', 'P2', 'S', 'Idle fidgets',
     'Idle is only breathing; INKWAVE had 7 fidgets.',
     ['CHAR-17'], ['anim'], [])
item('AN7', 'anim', 'polish', 'P1', 'S', 'Melee swing pose by eye',
     'Part of C3.',
     ['NOTES-8'], ['anim'], [])

# ---------------------------------------------------------------- maps
item('MP1', 'maps', 'polish', 'P1', 'S', 'Tester map pool and names',
     "Test Arena (grey test room) and 'Testing Map' are in every vote. Tidewater + Testing Map; Test Arena out of the vote. Testing Map's display name is yours to pick.",
     ['MAPS-4', 'TESTER-14', 'PARITY-11'], [], ['D4'])
item('MP2', 'maps', 'fix', 'P1', 'M', 'TestingMap: code-side ink fixes first, geometry list for you',
     "TestingMap is your own build: its 23 validator errors are your authoring, and you left its scenery alone on 10-11. Code-side first, no geometry touched: its own paint budget or NoPaint on unreachable faces (963 faces / ~670k cells against a 900 / 300k budget, so ink is ~2.5x blurrier than on Tidewater and every wall is blank on Low), WallSwimmable = false on the perimeter walls and the raised pads' launch at ~30 (the wall cap is reachable), and no low-contrast palettes there (unverified: screenshot all 5). The geometry list (6 duplicate parts, 24 overlaps, a cylinder that takes no ink) is for you to make or approve; flicker is unlikely.",
     ['MAPS-2', 'MAPS-3', 'MAPS-6', 'MAPS-7', 'INK-1', 'INK-7', 'NOTES-18', 'INK-2'], [], ['D2', 'D4'])
item('MP3', 'maps', 'add', 'P2', 'S', 'Validate maps at load',
     'MapValidator never runs on LoadMap.',
     ['MAPS-17'], [], [])
item('MP4', 'maps', 'add', 'P2', 'M', 'Per-map lighting and sky',
     'TimeOfDay is parsed but never applied.',
     ['MAPS-12'], [], [])
item('MP5', 'maps', 'add', 'Later', 'L', 'Tidewater art pass',
     'Blender meshes exist (re-export at 4 studs/m).',
     ['MAPS-13'], [], [])

# ---------------------------------------------------------------- bots
item('B1', 'bots', 'polish', 'P1', 'S', 'Bot difficulty for newcomers + live switch',
     "Rotation bots are always 'Fresh' with a near-instant first shot and 360° awareness. Start Chill, add a reaction floor and rear-awareness handicap, and a live admin switch.",
     ['BOTS-2', 'BOTS-3'], [], ['D8'])
item('B2', 'bots', 'add', 'P1', 'S', 'Last-resort unstick',
     '108 stuck hops in 90 s on TestingMap.',
     ['BOTS-5'], [], [])
item('B3', 'bots', 'polish', 'P2', 'S', 'Bot loadouts, painting and muzzle',
     'Uniform pick of 4 primaries; constant floor painting in TDM/CTF; ~27 % of bot shots miss the barrel-tip muzzle VFX.',
     ['BOTS-12', 'BOTS-9', 'BOTS-10', 'WEAPONS-17'], [], [])
item('F9', 'bots', 'fix', 'P2', 'S', 'Small bot fixes',
     'Admin `bots` caps at 8 but TestingMap is 10; a live bot vanishes when a human deploys; bots respawn faster than humans.',
     ['BOTS-13', 'BOTS-8', 'BOTS-14'], [], [])

# ---------------------------------------------------------------- perf
item('F4', 'perf', 'fix', 'P2', 'S', 'Stop sending 17,041 unused draft UI pieces to every player',
     'At server start the UI folder, including about 48 parked Draft screens (17,041 of 23,449 UI pieces, 73 %), is copied into ReplicatedStorage, so every player downloads it. They are never bound or preloaded, so they are not why the Studio join took ~26 s (a live desktop join bound the UI in 1.7 s); the cost is extra download and phone memory, not measured. Fix: move Drafts to ServerStorage before the copy, and repoint the Studio preview tools that read them.',
     ['HUD-4', 'NET-8', 'TESTER-12', 'NOTES-13', 'PARITY-7'], ['fixes'], [])
item('N1', 'perf', 'check', 'P1', 'M', 'Lag pass on hit registration',
     "First (S), on a live server: compare Roblox's GetNetworkPing with a measured round trip, since every shot allowance assumes ping / 2 is one-way. Then (M) a 150-250 ms lag session watching refusals of shots fired off jump pads and falls (the origin carry is where the scale matters; timing checks are clamped, so sniper charges and pistol taps are barely affected), plus a strafing target at 250 and 400 ms for far-away testers.",
     ['WEAPONS-12', 'NET-14'], [], [])
item('N2', 'perf', 'add', 'P1', 'S', 'Hotfix plan',
     "After each publish, run 'Migrate to latest update': old servers keep old code, so testers re-report bugs already fixed. If a publish bumps the profile schema, an old server also kicks players whose profile a newer server saved: no schema bumps during the test (G21).",
     ['NET-9'], [], ['D37'])
item('N3', 'perf', 'fix', 'P1', 'S', 'Avatar / puppet pools sized for 5v5',
     "The avatar cache, warm set and puppet pool hold 12; TestingMap's 10v10 needs 22 (2 × 10 + 2), so about 8 avatar clones are built at round start, a ~120-250 ms hitch in Studio and worse on phones. Raise WarmSize and MaxPooled to 22 (only needed if TestingMap goes back to 10v10, D2).",
     ['CHAR-3'], [], [])
item('N4', 'perf', 'fix', 'P2', 'M', 'Paint snapshot + nav build',
     'Late-join snapshot may be hundreds of KB on TestingMap; the nav graph build freezes the server ~395 ms per map load.',
     ['INK-8', 'NET-13'], [], [])
item('N5', 'perf', 'fix', 'P2', 'S', 'Log noise',
     'rbxassetid://203785492 fails 3x per match; bot Movement.Flight reports flood the log.',
     ['NET-12', 'NOTES-20', 'BOTS-4', 'MOVE-2', 'NET-4'], [], [])
item('F12', 'perf', 'fix', 'P2', 'S', 'Client top-up prediction at high ping',
     "The client doesn't predict the auto top-up, so the gun can run dry early at 200-300 ms.",
     ['WEAPONS-9'], [], [])

# ---------------------------------------------------------------- ip
item('I1', 'ip', 'fix', 'P1', 'M', 'Outside eyes: credits and permissions',
     "Before people outside the team see it: credits for third-party assets (Credits names no asset or sound creators), written permission for the two re-uploaded commSplats2 textures or our own replacements, the Ivory Arsenal licence on file, and the one 'inkling' line in the FFA text. For the 3 pack textures with no fallback, ask or make our own; don't re-upload more. The words pass (splat / Splatted / Super Jump / turf) is your open IP plan D5: it rewrites text you drew in Figma and those words are not Nintendo marks (10-12 research), so it waits for D5 and a public test.",
     ['PARITY-5', 'PARITY-12', 'VFX-17', 'NOTES-21', 'PARITY-16'], [], ['D22'])
item('I2', 'ip', 'fix', 'P2', 'S', 'Patent-close rules (after your IP answers)',
     'Small config changes: the victim paint burst on splats, turf medals in TDM/CTF results, the slide blocked by enemy ink. The respawn teammate pick is not small for you: it turns off Super Jump planning on respawn, which you rebuilt on 10-11 (pins 1-9) and 10-16 (the InkShot map). It is IP plan D6, still open, so it waits for your answer.',
     ['PARITY-1', 'PARITY-2', 'PARITY-4', 'PARITY-8'], [], ['D22'])
item('I3', 'ip', 'add', 'Later', 'L', 'The big IP decisions: squid form, paint-by-shot, map camera',
     "Squid look, ink tank and hold-Shift form are the highest-risk items, then permanent paint from every shot and the overhead diorama map. Decide before a public test (IP plan D1-D9); the models video shows a 'goo form' option.",
     ['PARITY-3', 'CHAR-6', 'PARITY-13', 'PARITY-14'], ['models'], ['D22'])

# ---------------------------------------------------------------- later
item('L1', 'later', 'add', 'Later', 'L', 'More modes',
     'Turf War (IP decision), FFA / Gun Game / Duel need a free-for-all deploy path.',
     ['MATCH-13', 'MATCH-14', 'PARITY-15', 'PARITY-20', 'BOTS-15', 'CHAR-15'], [], ['D3'])
item('L2', 'later', 'add', 'Later', 'L', 'A second real stage',
     'Port Kelpline Terminal or Halyard Marina.',
     ['PARITY-11'], [], [])
item('L3', 'later', 'add', 'Later', 'L', 'Boss Battle (Hullbreaker)',
     'Never ported.',
     ['PARITY-17'], [], [])
item('L4', 'later', 'add', 'Later', 'M', 'Team communication',
     'No team chat channel and no quick signals.',
     ['CRITIC-9'], [], [])
item('L5', 'later', 'add', 'Later', 'L', 'Ink decay in long rounds',
     'Paint never fades in 10-minute rounds.',
     ['INK-14'], [], [])
item('L6', 'later', 'add', 'Later', 'M', 'Weapon classes and ability 2-3',
     'Revive Splatling / Dualies as new guns; a real Z ability.',
     ['PARITY-19'], [], [])
item('L7', 'later', 'add', 'Later', 'M', 'Practice area',
     'Ink, swim, refill, dummies before the first match.',
     ['TESTER'], ['models'], ['D16'])
item('L8', 'later', 'add', 'Later', 'M', 'Bots use jump pads',
     'NavGrid has no pad edges.',
     ['MAPS-18', 'BOTS-11'], [], [])
item('L9', 'later', 'polish', 'Later', 'M', 'HUD scale, sound pips, more accessibility',
     'Beyond colour-blind inks.',
     ['CRITIC-8'], [], [])
item('L10', 'later', 'add', 'Later', 'M', 'First person for everyone',
     'First person is Studio-only by your 10-11 choice (live games are third person). Opening it to everyone would reverse that and needs arms, recoil and a draw on the view gun: only if you ask.',
     ['CHAR-18'], [], [])

if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__))
    ids = [x["id"] for x in I]
    dup = {i for i in ids if ids.count(i) > 1}
    assert not dup, dup
    json.dump({"sections": SECTIONS, "items": I}, open(os.path.join(here, "items.json"), "w"), indent=1)
    names = dict(SECTIONS)
    out = []
    for key, name in SECTIONS:
        rows = [x for x in I if x["sec"] == key]
        if not rows: continue
        out.append(f"### {name}\n")
        out.append("| ID | Item | Kind | Priority | Effort | Video |")
        out.append("|---|---|---|---|---|---|")
        for x in rows:
            v = ", ".join(x["vid"]) or "–"
            out.append(f"| **{x['id']}** | **{x['title']}.** {x['what']} | {x['kind']} | {x['pri']} | {x['eff']} | {v} |")
        out.append("")
    open(os.path.join(here, "tables.md"), "w").write("\n".join(out))
    from collections import Counter
    print(len(I), "items;", dict(Counter(x["pri"] for x in I)), dict(Counter(x["kind"] for x in I)))
