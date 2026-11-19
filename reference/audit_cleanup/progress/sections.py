# Plan-level status for the audit progress page (build_page.py). Status codes match the findings:
# fixed (done), closed (done, no change needed), in_progress (working on), left_user (for the user),
# left_later (parked). `chip` overrides the chip's words; the colour comes from `st`.
# State: 2026-11-14 00:57Z, final pass done; nothing published.

PLAN_URL = "https://claude.ai/artifact/QymFTnFzm5DzCx7NKFpuvr"
PAUSED_TEXT = "Finished 14 Nov, 05:10 UTC (rounds 6-8)"
PILL_CLASS = "done"

AREAS = [
    ["server_match", "Server match"],
    ["server_meta", "Server meta"],
    ["shared", "Shared"],
    ["client_gameplay", "Client gameplay"],
    ["client_ui_hud", "Client UI HUD"],
    ["client_ui_lobby", "Client UI lobby"],
    ["client_ui_meta", "Client UI meta"],
]
AREA_SHORT = {
    "server_match": "server match", "server_meta": "server meta", "shared": "shared", "client_gameplay": "gameplay",
    "client_ui_hud": "HUD", "client_ui_lobby": "lobby", "client_ui_meta": "UI meta",
}

BOARD = {
    "done": [
        "All 10 “Fix first” items are fixed and live in the WIP place.",
        "{fixed} findings fixed and {closed} closed after a check, out of 379.",
        "Full test suite on 14 Nov (05:00 UTC): 9,357 passed, 0 failed, with Studio in front; every script's checksum accounted for.",
        "Leaving mid-round works: a press during the 5 s combat lock queues the leave, and you leave the moment it ends.",
        "Your Gamemode Selector is live and covered: opens from PLAY, one click queues, Backspace closes.",
        "Every lobby screen runs at 58-60 fps on PC; the bot movement checks cost 56% less in a 10v10 match.",
        "Ranked removed everywhere; 75 Developer Products with their ids in the shop; the launch check passes.",
        "Phone / touch layouts, region-first matching, a noclip check, the soft shutdown and your own ink textures are built, each behind a switch for your call.",
        "Place cleaned twice after backups (v1615, v1731); a whole-game dead-code scan found nothing certainly dead.",
        "TestingMap: 23 map-check errors → 0; server-only modules no longer ship to players; Max Players is 20.",
    ],
    "workIntro": "Nothing is running. Every chat finished, and the final pass ended at 05:10 UTC on 14 Nov.",
    "work": [
        {"title": "Nothing in progress", "who": "every chat is idle",
         "text": "What's left needs you: a decision, a device or live check, or publishing (right panel)."},
    ],
    "blocked": "The weapons and abilities line-up has a full plan with 17 decisions waiting for you (reference/weapons_lineup/PLAN.md); nothing is built. Nothing is published.",
    "left": [
        {"title": "Before you publish", "items": [
            "Make a named save, then publish yourself; Claude never publishes.",
            "Check that the experience's compliance answers cover the crates (paid random items).",
            "Set the switches in the release checklist (5b); each one has a recommendation.",
            "Optional: upload the 75 product icons (art in products/icons).",
        ]},
        {"title": "Checks only you can run", "items": [
            "A phone (touch, a notch) and a gamepad: HUD, menus, the round 7 layout switches, the leave countdown and sounds.",
            "Two accounts: party invite, join and leave, a gift, a test purchase.",
            "Live servers: teleports and back; the two-server test (ReserveFlow); room / reconnect retries; region-first with two regions; publish once with players in to see the update-day move.",
            "A load test with real players on several servers (the 10v10 bot match is over the 5 ms budget in Studio).",
        ]},
        {"title": "Your calls", "items": [
            "{left_user} findings wait on a decision or a device check; pick “For you” in the list below to see each one.",
            "Switches built but off: six game rules, Auto quality, seconds-based timers, simpler titles, crate low detail, faster lobby start, Settings device settle, the phone layouts, region-first, noclip, room retries, soft shutdown.",
            "Five dead-code calls (reference/audit_cleanup/dead_code/REPORT.md) and the 17 weapons line-up decisions.",
            "Replace the Update List sample cards with your real notes.",
            "Accept the audit batch when you're happy, so its AuditRollback folder can go.",
        ]},
        {"title": "Later", "items": [
            "Building the weapons and abilities line-up (after your 17 picks).",
            "Drafts and old screen versions, and your hands-off LobbyHUD files, kept by your picks.",
            "{left_later} findings parked with a reason (see the list below).",
        ]},
    ],
}

S = []  # sections in the plan's order

S.append({"id": "order", "title": "What to do next: order of work", "open": True,
          "intro": "The plan's seven steps, in its order.",
          "rows": [
    {"item": "1. Stop the data-loss paths", "st": "fixed", "chip": "Done",
     "note": "Fixes 1 and 2 are live with tests. A live session lock is no longer taken by force, a failed load no longer leaves a player unsaved, and purchases are logged in the profile (profile v14)."},
    {"item": "2. Fix the match-flow bugs", "st": "fixed", "chip": "Done",
     "note": "Fixes 4, 5 and 10 are live. The final playtest's vote showed no test arena.",
     "owed": "a failed teleport back to the lobby can only be tried on live servers."},
    {"item": "3. Clean the place", "st": "fixed", "chip": "Done",
     "note": "1,476 instances and 82 scripts removed on 12 Nov after a backup (v1615); the 10 rollback folders of the builds you accepted removed on 14 Nov after a backup (v1731). Drafts stay (your pick)."},
    {"item": "4. One clean-up library, then fix the leaks", "st": "fixed", "chip": "Done",
     "note": "Your pick: the team's own Maid, with named slots added. Wipe, invite-card and lobby-avatar leaks fixed."},
    {"item": "5. Measure, then fix speed", "st": "fixed", "chip": "Done on PC",
     "note": "Fixes 6 and 7 are live; the lobby speed pass went live on 13 Nov, and every lobby screen now runs at 58-60 fps on PC.",
     "owed": "MicroProfiler numbers on a phone."},
    {"item": "6. Settle the launch decisions", "st": "fixed", "chip": "Done",
     "note": "Crate odds per skin, admin roles, the shot-time clamp, and the shop: 75 products with their ids in the configs. The launch check passes with 0 errors."},
    {"item": "7. Get ready for scale, then a load test", "st": "left_user", "chip": "For you",
     "note": "The code side is live (analytics, teleport retries, update-day notice, request budgets).",
     "owed": "the load test with real players."},
]})

S.append({"id": "libs", "title": "Libraries: adopt, keep or decide",
          "rows": [
    {"item": "Clean-up", "st": "fixed", "chip": "Done",
     "note": "Your pick over Janitor / Trove: the team's own Maid, with Janitor-style named slots (Foundation/Maid tests 31 / 0)."},
    {"item": "Player data", "st": "closed", "chip": "Decided",
     "note": "Kept the custom data code (your pick) and fixed the four data items the plan names, with tests."},
    {"item": "Networking", "st": "closed", "chip": "Kept",
     "note": "Kept the custom Net layer, as advised. The new SplatPayout event went through it."},
    {"item": "Start-up and structure", "st": "fixed", "chip": "Done",
     "note": "Kept the custom Loader. A server whose start fails now turns players away instead of staying half alive (shared #9)."},
    {"item": "Tests", "st": "fixed", "chip": "Kept",
     "note": "Kept the custom runner. The full suite passed on 14 Nov: 9,244 tests, 0 failed, with Studio in front."},
    {"item": "Admin commands", "st": "fixed", "chip": "Done",
     "note": "Roles with a capability per command; both developers are Owner, so nothing changes for you. Economy commands confirm and keep daily totals for other roles."},
]})

S.append({"id": "scale", "title": "Getting ready for global matchmaking",
          "rows": [
    {"item": "Ranked", "st": "fixed", "chip": "Removed",
     "note": "Ranked is removed (your call): one switch hides it everywhere. The profile-backed ranked record (v15) stays in case it ever comes back."},
    {"item": "Matchmaking queues", "st": "closed", "chip": "Checked",
     "note": "Already one queue per playlist. There are no skill bands; ranked widens its rating window instead."},
    {"item": "Wasted requests", "st": "fixed", "chip": "Done",
     "note": "One custom room per player every 5 s, and a room code's claim now expires and is released when the room closes (server match #8, #36)."},
    {"item": "Saving", "st": "fixed", "chip": "Done",
     "note": "One save per player per autosave. The admin command `budgets` prints DataStore and MemoryStore requests per minute against Roblox's limits."},
    {"item": "Match servers (reserved-server API)", "st": "fixed", "chip": "Built, off",
     "note": "Roblox's docs confirm the access-code calls are deprecated. The TeleportAsync path is built and tested behind a switch; today's flow stays the default.",
     "owed": "the live two-server test, then flip the switch."},
    {"item": "Update day", "st": "fixed", "chip": "Done",
     "note": "A server that closes for an update shows the notice and saves everyone first. A soft-shutdown teleport is built behind a switch (off); Roblox's own update restart may already move players.",
     "owed": "publish once with players in a lobby to see which happens."},
    {"item": "Teleports", "st": "fixed", "chip": "Done",
     "note": "Every server teleport retries with a short backoff, then reports a failure the client already handles; failures are counted."},
    {"item": "Regions", "st": "fixed", "chip": "Built, off",
     "note": "Region-first matching is built behind QueueConfig.Matchmaking.RegionFirst (off): same region first, widening after 6 s.",
     "owed": "a live test with players in two regions, then your call."},
    {"item": "Knowing what happens", "st": "fixed", "chip": "Done",
     "note": "Analytics events: QueueTime, MatchFill, TeleportFailed, Kick, SaveFailed (ids and categories only).",
     "owed": "look at them in the Creator Dashboard after publishing."},
    {"item": "Load test", "st": "left_user", "chip": "For you",
     "note": "A private test with real players across several servers, reading `budgets` while it runs. In Studio a 10v10 bot match ran over the 5 ms server budget (bots are most of it; their movement checks now cost 56% less)."},
]})

S.append({"id": "playtests", "title": "Playtests in Studio: what the audit could not cover",
          "intro": "The audit's two playtests could not reach these. Where they stand now:",
          "rows": [
    {"item": "Leaving a match mid-round", "st": "fixed", "chip": "Fixed",
     "note": "Fixed 14 Nov: a LOBBY / L / Y press during the 5 s combat lock queues the leave, which goes out the moment the lock ends; a press under a respawn plays the error sound. Checked in a playtest: back in the lobby.",
     "owed": "a look at the “LEAVING IN n” countdown and its sounds on a device."},
    {"item": "A failed return to the lobby", "st": "left_user", "chip": "For you",
     "note": "Fixed in code with a test (the Lobby button works again after a failed trip). It can only be forced on live servers."},
    {"item": "Shop and Pass screens", "st": "fixed", "chip": "Checked",
     "note": "Opened in the 14 Nov playtest with Weapons, Inventory, Party and Update List, all at 58-60 fps with no errors."},
    {"item": "Robux purchases", "st": "left_user", "chip": "For you",
     "note": "The 75 products and their ids are in place and match Roblox.",
     "owed": "a test purchase by you, or one on the published game."},
    {"item": "Parties with real players", "st": "left_user", "chip": "For you",
     "note": "Needs two accounts."},
    {"item": "Real teleports between servers", "st": "left_user", "chip": "For you",
     "note": "Needs the published game."},
    {"item": "Phones, touch and gamepad", "st": "left_user", "chip": "For you",
     "note": "Needs the devices."},
]})

S.append({"id": "fixfirst", "title": "Fix first", "open": True,
          "intro": "The ten High items, ordered by how much a player would lose.",
          "rows": "__FIXFIRST__"})

S.append({"id": "decide", "title": "Decide before launch",
          "rows": [
    {"item": "Crate odds", "st": "fixed", "chip": "Done",
     "note": "One odds table per skin used by both the roll and the display; the policy check also runs on opening (fails closed)."},
    {"item": "Admin tools on live servers", "st": "fixed", "chip": "Done",
     "note": "Crate rigging is Studio-only; powers end when a ranked match starts and when the last admin leaves; roles per command; a durable audit log."},
    {"item": "Shooting timing", "st": "fixed", "chip": "Done",
     "note": "The server clamps a claimed shot time to its own clock (test FutureClientTime). The burst allowance stays (your pick)."},
    {"item": "Rules readable by clients", "st": "fixed", "chip": "Done",
     "note": "Server-only numbers moved to a server config with a guard test; a kick needs two kinds of evidence."},
    {"item": "Data edge cases", "st": "fixed", "chip": "Done",
     "note": "A healthy save lock is never taken by force (the joining player is told the save is still running), a load that throws kicks the player, and purchases are logged in the profile (v14).",
     "owed": "a two-server check of the lock on live servers."},
    {"item": "Crate opening on a slow server", "st": "fixed", "chip": "Done",
     "note": "The client now waits 30 s instead of 10 s for the server before it offers Try again (UI meta #4).",
     "owed": "a live check on a slow server."},
    {"item": "Friend avatars on bots", "st": "fixed", "chip": "Done",
     "note": "Bots keep the friend's look (your pick) but no longer send the friend's user id (HideFriendIds on)."},
    {"item": "Shop is not ready to sell", "st": "fixed", "chip": "Done",
     "note": "Renamed KOI SKIN BUNDLE; 75 products at fixed prices with their ids in the configs; the launch check passes.",
     "owed": "the discount badge from the live price is your call."},
    {"item": "Reserved servers", "st": "fixed", "chip": "Built, off",
     "note": "The new teleport path is built behind a switch; today's flow stays the default.",
     "owed": "the live two-server test before switching."},
    {"item": "Reduce Motion", "st": "closed", "chip": "Your pick",
     "note": "Stays ignored game-wide (your 12 Oct pick)."},
    {"item": "Broken Party icon", "st": "fixed", "chip": "Fixed",
     "note": "Re-uploaded and swapped on the 12 images; in the 14 Nov playtest the Party screen loaded with no asset error."},
]})

S.append({"id": "remove", "title": "Can be removed",
          "intro": "Removed on 12 Nov after a backup of every script and instance (Version History v1615).",
          "rows": [
    {"item": "Party UI rollbacks", "st": "fixed", "chip": "Removed", "note": "Both folders, 78 scripts."},
    {"item": "Weapon Inspect rollbacks", "st": "fixed", "chip": "Removed",
     "note": "Accepted 13 Nov; removed 14 Nov after a backup of every script and instance (Version History v1731)."},
    {"item": "Update List, first- and third-person polish, Avatar R6 rollbacks", "st": "fixed", "chip": "Removed",
     "note": "Removed 14 Nov with the same backup (v1731)."},
    {"item": "Test arena left behind", "st": "fixed", "chip": "Removed",
     "note": "The test runner builds its own arena per run; the vote reads only the rotation."},
    {"item": "Temporary spec files", "st": "fixed", "chip": "Removed", "note": "DsSpecsCheck."},
    {"item": "Old VFX pack", "st": "fixed", "chip": "Removed", "note": "943 instances."},
    {"item": "Logo backup, import staging, empty folders", "st": "fixed", "chip": "Removed", "note": "About 125 instances."},
    {"item": "Stray sounds", "st": "fixed", "chip": "Removed",
     "note": "39 by then (the audit counted 37), all the same ping. No game script makes them, so watch for them coming back."},
    {"item": "Leftover dev items", "st": "fixed", "chip": "Removed",
     "note": "The temp module and BaseFieldBackups. DevTools' test-result attributes stay on purpose (test runs write there)."},
    {"item": "Parked screen designs (Drafts)", "st": "left_user", "chip": "Kept",
     "note": "Kept by your pick (12 Nov). Players don't download them (the server parks them at start), but they double the place's size."},
    {"item": "Old screen code (EquipView V1–V4 and others)", "st": "left_user", "chip": "Kept",
     "note": "Kept with the drafts (your pick); about 13,000 lines ship to every player."},
    {"item": "Scaler scripts inside UI templates", "st": "closed", "chip": "Kept",
     "note": "Kept on purpose: the Figma import makes one per screen, and the server strips them at start, so players never run or download them."},
    {"item": "Loose models in the world", "st": "left_later", "chip": "Later",
     "note": "Kept for the weapons line-up; move PBR Textured Guns out of Workspace when they are wired in."},
    {"item": "Old loading screen", "st": "left_user", "chip": "Kept",
     "note": "Kept as the v2 screen's fallback (Style V1)."},
    {"item": "Animation save (RBX_ANIMSAVES)", "st": "left_user", "chip": "Kept",
     "note": "Holds one animation, Squid_Swim_Demo (48 keyframes), that nothing in the game plays; probably its only copy.",
     "owed": "publish it from the Animation Editor before ever removing it."},
    {"item": "Retired weapons", "st": "left_later", "chip": "Later",
     "note": "The dead-code scan confirms the Dualies type is unused; the weapons line-up plan decides what stays."},
    {"item": "Tests that point at missing things", "st": "fixed", "chip": "Done",
     "note": "116 suspect spec lines checked by the four chats; dead cases repointed or removed, the rest are names made at run time."},
]})

S.append({"id": "keep", "title": "Keep",
          "rows": [
    {"item": "Test suite", "st": "closed", "chip": "Kept", "note": "Runs in Studio only."},
    {"item": "TestingMap", "st": "closed", "chip": "Kept", "note": "Kept, and its 23 map-check errors fixed (see Round 4)."},
    {"item": "Dev tools", "st": "closed", "chip": "Kept", "note": "Studio only; the new LaunchCheck lives here."},
    {"item": "Admin dashboard template", "st": "closed", "chip": "Kept"},
    {"item": "Weapon models and skins", "st": "closed", "chip": "Kept"},
    {"item": "Duel and Team Deathmatch modes", "st": "closed", "chip": "Kept"},
]})

S.append({"id": "modular", "title": "Modular, fast, tested",
          "rows": [
    {"item": "Clean-up written by hand", "st": "fixed", "chip": "Done",
     "note": "One shared clean-up helper (Maid with named slots); the leaks it caused are fixed."},
    {"item": "Copied code", "st": "fixed", "chip": "Done",
     "note": "The shared part of the splatted screen, the map helpers, the view-gun feel and the paint rules each live in one place now."},
    {"item": "Copied numbers", "st": "fixed", "chip": "Done",
     "note": "Screens read limits, names and prices from their configs; the server's duplicate lists have one owner each."},
    {"item": "Versions side by side", "st": "left_user", "chip": "Kept",
     "note": "Old screen versions stay as fallbacks (your pick)."},
    {"item": "Logic inside configs", "st": "closed", "chip": "Decided",
     "note": "BalanceConfig.Apply stays (the Balance Editor needs it); a missing BalanceConfig now warns in Studio."},
    {"item": "Make it fast: per-frame work", "st": "fixed", "chip": "Done on PC",
     "note": "HUD, menus, gameplay and the lobby are done; the lobby pass went live on 13 Nov.",
     "owed": "phone measurements."},
    {"item": "Make it tested: a test for each fix", "st": "fixed", "chip": "Done",
     "note": "New tests under Audit/Server, Gameplay, Hud and Lobby, plus the dead-spec clean-up."},
    {"item": "Make it tested: suite green and one full loop", "st": "fixed", "chip": "Done",
     "note": "14 Nov: full suite 9,244 passed, 0 failed; one full playtest with the console open, no script errors."},
    {"item": "Make it tested: where players are", "st": "left_user", "chip": "For you",
     "note": "A phone, a gamepad, two players in a party, then a load test."},
]})

S.append({"id": "rules", "title": "Team rules to keep it clean",
          "rows": [
    {"item": "Player data is never deleted on load", "st": "fixed", "chip": "Checked", "note": "Guarded by a test (UnknownIds)."},
    {"item": "Every per-player table is cleaned when the player leaves", "st": "fixed", "chip": "Done",
     "note": "The tables the audit found are fixed; this one stays a rule, with no automatic check."},
    {"item": "Nothing allocates per frame", "st": "fixed", "chip": "Done",
     "note": "HUD, gameplay and lobby done (the lobby pass went live on 13 Nov)."},
    {"item": "Every screen owns its clean-up", "st": "fixed", "chip": "Done", "note": "Through the shared Maid."},
    {"item": "The client's clock can only make things later", "st": "fixed", "chip": "Checked", "note": "Test FutureClientTime."},
    {"item": "Server-only numbers stay on the server", "st": "fixed", "chip": "Checked", "note": "Guard test ServerOnly."},
    {"item": "Test tools are Studio-only", "st": "fixed", "chip": "Checked",
     "note": "Test hooks error outside Studio (HooksStudioOnly), crate rigging is Studio-only, test maps stay out of the vote, and the launch check flags “test” names."},
    {"item": "Rollbacks live outside the place", "st": "fixed", "chip": "Done",
     "note": "The accepted builds' 10 rollback folders are gone (backup v1731); only the audit's own AuditRollback stays until you accept the audit batch."},
    {"item": "Before each release: tests, one loop, the launch list", "st": "fixed", "chip": "Done",
     "note": "RELEASE_CHECKLIST.md and the LaunchCheck module.",
     "owed": "run it before each publish."},
]})

S.append({"id": "round4", "title": "Added along the way (not in the plan)",
          "rows": [
    {"item": "TestingMap map-check errors", "st": "fixed", "chip": "Done",
     "note": "23 → 0 with no change to its look or play: bot paths identical, 20 bots played a CTF round on it. The follow-up checks passed on 13 Nov (copies identical, rollback rehearsed, turf counts explained)."},
    {"item": "75 Developer Products", "st": "fixed", "chip": "Done",
     "note": "Created at fixed prices (Managed pricing off); their ids are in the shop configs and match Roblox; the launch check passes."},
    {"item": "Remove Ranked", "st": "fixed", "chip": "Done",
     "note": "One switch hides Ranked everywhere: server, Gamemodes screen, menus and gameplay. Players' ranked records stay untouched."},
    {"item": "Builds you accepted", "st": "fixed", "chip": "Done",
     "note": "Weapon inspect, first- and third-person polish, Update List and Avatars R6: their 10 rollback folders removed after a backup (v1731)."},
    {"item": "Server-only modules sent to players (shared #37)", "st": "fixed", "chip": "Done",
     "note": "You approved it: 18 modules moved next to their server readers; a guard test keeps them there."},
    {"item": "Round 5: the rest of the list", "st": "fixed", "chip": "Done",
     "note": "Clean-ups, the projectile cap, six recommended switches turned on, and every undecided rule or look option built behind a switch that stays off."},
    {"item": "Studio restart for memory", "st": "fixed", "chip": "Done",
     "note": "Twice (22:14 and 00:25 UTC): swap reached 8-12 GB on this 8 GB Mac. Each reopen kept every change."},
    {"item": "Your Gamemode Selector", "st": "fixed", "chip": "Live",
     "note": "Swapped in at 23:15 UTC on 13 Nov by its own session; covered by the 14 Nov suite and playtest (opens from PLAY, one click queues, Backspace closes)."},
    {"item": "Season tracks roll forward only", "st": "fixed", "chip": "Done",
     "note": "Found during round 5: an old server could replace a newer season's track on update day. Fixed with a test (R5-17)."},
    {"item": "Final pass", "st": "fixed", "chip": "Done",
     "note": "14 Nov, 00:25-00:57 UTC: Studio restarted, 10 rollback folders removed after a backup, full suite 9,244 / 0, every script's checksum accounted for, one full playtest, the server's probe."},
    {"item": "Leave queue (your “Yes, fix it”)", "st": "fixed", "chip": "Done",
     "note": "A press during the combat lock now queues the leave; checked in the final playtest."},
    {"item": "Rounds 6-8: the rest of the list", "st": "fixed", "chip": "Done",
     "note": "Measured and closed the speed findings, built the remaining fixes and options behind switches, phone / touch layouts, region-first, noclip, soft shutdown, own textures, HUD teardown."},
    {"item": "Dead-code scan", "st": "fixed", "chip": "Done",
     "note": "All 1,987 scripts mapped; nothing certainly dead, so nothing removed; five small calls for you (dead_code/REPORT.md)."},
    {"item": "Final pass 2", "st": "fixed", "chip": "Done",
     "note": "14 Nov 04:54-05:10 UTC: Studio restarted, full suite 9,357 / 0, 0 unexplained checksums, playtest of the selector and the leave queue."},
    {"item": "Weapons and abilities line-up", "st": "left_user", "chip": "Plan ready",
     "note": "A full build plan with 17 decisions (reference/weapons_lineup/PLAN.md and its page); nothing built.",
     "owed": "your 17 picks, then the build."},
]})

FOOT = [
    "Statuses: Fixed = changed and live in the WIP place (not published). Closed = checked, no change needed (not a bug, measured cheap, or your pick). Working on = being built or drafted now. For you = needs your decision, a device, a live test or publishing. Later = parked with a reason.",
    "Sources: each chat's change log in reference/audit_cleanup (CHANGES.md files, DECISIONS_OVERNIGHT.md, ROUND4.md).",
]

# Fix first: each card's findings; the row's status is the least-done of them (fixed > closed > in_progress > ...).
FIX_FIRST = [
    ("1. Owned items are silently deleted on load", [("server_meta", 1)], "__FF1__"),
    ("2. Admin data reset wipes gems", [("server_meta", 2)], "__FF2__"),
    ("3. Ranked progress is not saved", [("server_match", 2)], "__FF3__"),
    ("4. Player left out of a match for good", [("server_match", 1)], "__FF4__"),
    ("5. Stuck after a failed return to lobby", [("client_gameplay", 1)], "__FF5__"),
    ("6. The HUD does heavy work every frame", [("client_ui_hud", 1)], "__FF6__"),
    ("7. The tactical map scans the whole map each frame", [("shared", 1)], "__FF7__"),
    ("8. UI objects leak on every wipe, invite card and failed avatar",
     [("client_ui_meta", 1), ("client_ui_lobby", 1), ("client_ui_lobby", 2)], "__FF8__"),
    ("9. The showroom camera can freeze for good", [("client_ui_lobby", 3), ("client_ui_lobby", 4)], "__FF9__"),
    ("10. The tests' arena shows up in the map vote", [], "__FF10__"),
]
FIX_FIRST_NOTES = {   # title -> (note, owed); from the chats' records
    "1. Owned items are silently deleted on load":
        ("Unknown crate, consumable, boost, passive and title ids are now kept on load (test UnknownIds).", ""),
    "2. Admin data reset wipes gems":
        ("The reset keeps gems, coins, crates and the other paid fields, saves a backup first and stops if the backup fails (test ResetData).", ""),
    "3. Ranked progress is not saved":
        ("Live servers refuse ranked while its storage is in memory only, and the ranked record now lives in the player profile (v15).", ""),
    "4. Player left out of a match for good":
        ("The sent-back and on-trip flags are cleared when a player arrives and when they leave (test ReceiverRequeue).", "a check with two live servers."),
    "5. Stuck after a failed return to lobby":
        ("The 25 s give-up now resets the trip, so LOBBY and L work again, with a retry notice (test MatchTripReturnGiveUp).", "a test on live match servers."),
    "7. The tactical map scans the whole map each frame":
        ("The tactical map keeps its spawn pad per map and team and looks it up again only when one of them changes; map queries are cached per map.", ""),
    "6. The HUD does heavy work every frame":
        ("Writes only on change, looks things up once, casts enemy-bar rays 10 times a second. Per frame: lobby 2.54 → 0.08 ms, match 3.21 → 1.03 ms.", "phone measurements."),
    "8. UI objects leak on every wipe, invite card and failed avatar":
        ("Wipe droplets are reused (they stayed at 64 through four wipes), invite cards release their connections, and a broken lobby avatar retries every 2 s, at most five times.", ""),
    "9. The showroom camera can freeze for good":
        ("A step that errors now closes the room and gives the camera back, and the Test Range stops building once the showroom is gone (test RangeGuards).", ""),
    "10. The tests' arena shows up in the map vote":
        ("SpecArena was removed from the saved place, the vote reads only the rotation lists (test VoteMaps), and the final playtest's vote had no test arena.", ""),
}
FIX_FIRST_STATUS = {"10. The tests' arena shows up in the map vote": "fixed"}  # cards no finding backs

_RANK = ["open", "left_later", "left_user", "in_progress", "closed", "fixed"]


def fix_first_rows(by_key):
    out = []
    for title, keys, placeholder in FIX_FIRST:
        sts = [by_key[k]["st"] for k in keys if k in by_key]
        st = min(sts, key=_RANK.index) if sts else FIX_FIRST_STATUS.get(title, "open")
        note, owed = FIX_FIRST_NOTES.get(title, (placeholder, ""))
        ids = ", ".join(f"{AREA_SHORT[a]} #{n}" for a, n in keys)
        row = {"item": title, "st": st, "chip": "Done" if st == "fixed" else None,
               "note": note + (f" (finding {ids})" if ids else "")}
        if owed:
            row["owed"] = owed
        if row["chip"] is None:
            del row["chip"]
        out.append(row)
    return out
