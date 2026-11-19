# Round 5: the findings still marked "Later" or "For you" that code can close (2026-11-13, ~22:2xZ)

The user (22:2xZ): "keep going through the list" (the progress page's Left list). The lead sorted the 73 findings left
(`progress/status.tsv`): this file is the part code can still close. Everything else stays for the user (a decision, a
phone / gamepad / live-server check, publishing) or for later (the Input Action System move, design work, the user's
hands-off LobbyHUD files), with the reason already in the progress page.

Same rules as round 4 (CONTRACT.md, ROUND4.md): your own files only, checksums, before/ after/, rollback gated on
after-checksums, records under a "Round 5" heading in your CHANGES.md, no new UI, long files stay long, never publish.
The user's blanket permission holds: take the audit's recommended fix. Anything players could notice (look, feel, rules,
rewards) goes behind a switch whose DEFAULT KEEPS TODAY'S BEHAVIOUR, with a decision row in DECISIONS_OVERNIGHT.md under
a new "## Round 5" heading (R5-n: item, pick, switch (default), owner) and a spec. Draft offline now; push in a window
AFTER your round 4 items (and audit-server's #37 move) are live, through the same .studio_lock queue (the Gamemode
Selector build shares it). Then message the lead "<name>: round 5 done" with counts, checksums, specs and what the
user owes.

## audit-server
1. Same behaviour, cleaner code: server_match #53 (RaycastParams filter type: Blacklist / Whitelist -> Exclude /
   Include), server_meta #53 (deprecated method names -> their current Async forms, same results; pcall where the new
   call can yield or throw), server_meta #55 (stale header comments: schema v15, who opens crates, what a reset keeps).
2. server_match #43: a per-owner cap on active projectiles, high enough that normal play never reaches it (config +
   spec). Pierce stays unused (note).
3. Rule options behind switches, default OFF (today), each with a spec and a decision row:
   server_match #14 (a match running when its server closes is settled: results and rewards, inside BindToClose's shared
   budget; if it can't fit safely, close it with that reason instead), #20 (environment-kill credit: a character lost
   without an elimination credits the last attacker within a short window), #30 (a super-jump cooldown in seconds,
   0 = today), #34 (QUIT MATCH gets the same results row and participation as a disconnect), server_meta #41 (a capped
   kick record in the profile: time, category; no bans), shared #43 (a new season pays tiers reached but not claimed,
   like MissionsConfig.AutoPayAtRollover).
4. Close with the reason "Ranked removed (the user, 13 Nov); revisit only if ranked returns": server_match #18, #51.
5. Stay parked (write the reason): #46, #47, #49 (measure first), #50 (the spawn token needs a live check), server_meta
   #20 (sharding needs every old server gone), #21 (unmeasured), server_match #37 (a live two-player test first).

## audit-gameplay
1. Same behaviour, cleaner code (specs where behaviour could drift): shared #20 (misleading type names), #21 (load-time
   checks move into the first call), #27 (the four paint-code guards), #35 (a signal wait returns when the signal is
   destroyed), #42 (deep-freeze QuestCatalog, MapPictures and the other config tables nothing writes, after checking
   both sides), #45 (the loading screen's small leftovers), client_gameplay #48 (log a failed quality lookup once).
2. server_match #45, schema part: drop the unused TargetPosition field from the two special request schemas, after
   audit-server confirms nothing reads it.
3. Recommended options behind switches, default OFF (today), spec + decision row each: client_gameplay #8 (one shared
   Auto quality resolver: small screens Low, else Medium / High; reports the resolved tier), #21 (rocket and fireball
   effects follow the quality tier's count scale and max distance), #46 (seconds, not frames, for puppet pose detail and
   trail expiry), #57 + #58 (never steal the local player's own 2D voices; about 24 voices on touch; restart a stolen
   charge loop when a voice frees).
4. shared #4: the recommended pick (accept the risk now; a server aim-statistics signal later) -> closed by decision row.
5. Stay for the user / later (no change): client_gameplay #10, #26, #42, shared #11, #28 (need a phone), #34, #56 (the
   Input Action System move), #39, #63, #69 (refactors when each file is next touched), shared #41, #44 (the user's
   assets / pick).

## audit-hud-ui
1. client_ui_hud #62: Ink RPG refusal feedback the same as the other slots, behind a switch, default OFF (today); spec +
   decision row.
2. Stay (write the reason if new): #10 (no live teardown), #23, #25, #26, #27, #28, #33, #34, #46, client_ui_meta #8,
   #30 (a design pick or a device check). #52 (Enter on RESET) is checked by the lead's final loop with keyboard input.

## audit-lobby-ui
Nothing new: the rest of yours needs a design, a phone, a live slow-boot check or the user's LobbyHUD files. After
Remove Ranked lands, send "round 4 done". The lead re-captures your perf numbers on a fresh Studio in the final pass.

## lead (final pass, after everyone's round 4 + 5)
lead/final_pass_r4.md, plus: the lobby perf re-capture on a fresh Studio, client_ui_hud #52 (arrow to RESET, press
Enter once: SURE? shows, nothing resets), the Party icon, audit-server's playtest_r4 probe, the progress page.
