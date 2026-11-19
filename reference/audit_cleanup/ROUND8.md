# Round 8: everything left that code can do (2026-11-14 ~02:2xZ)

The user (02:2xZ): "Go with your recommendation and open up multiple chats/worktrees to do this, but do everything that is
left. You have my permission on what needs to be done." (No git here, so chats, no worktrees; one shared WIP Studio.)

Stays with the user (not code, or not ours to do): publishing (never by Claude), real phone / gamepad / two-account /
live-server checks, the load test, the experience's compliance answers, accepting the audit batch (then AuditRollback
goes), the hands-off LobbyHUD files (client_ui_lobby #30 #44: the user's own work; ask before touching), Drafts + old
screen versions (the user's 11-12 pick: kept), the 75 product icons (art ready in products/icons; the built-in browser
cannot attach files: the user uploads them, or asks Claude to use Claude in Chrome). Left on purpose, with the audit's
own reason: the Input Action System move (client_gameplay #34 #56, "later"), server_meta #20 sharding (only at hundreds
of servers, needs every old server gone).

Rules: CONTRACT.md as before (own files or the files this brief gives you, checksums, before/ after/, rollback gated on
after-checksums, records under "## Round 8" in your CHANGES.md, rows R8-n in DECISIONS_OVERNIGHT.md under "## Round 8",
one .studio_lock queue shared with every chat and the Gamemode Selector build, at most 15 min a hold, both locks for a
playtest). Anything players could notice goes behind a switch whose DEFAULT KEEPS TODAY'S BEHAVIOUR, unless this brief
says otherwise. Studio: f5befaa2-27c0-4fe1-844c-a13b7132aa41 (list_roblox_studios; a restart only through the lead).
Never publish. When done: "<name>: round 8 done" to the lead (local_f73dc359-8739-4eed-a874-3732fd62b889 is the lead's
session; message it) with counts, checksums, specs and what the user owes.

## A. audit-server (existing chat)
1. Full-match server budget (the plan's "Make it fast": server step under 5 ms in a full match): one 10v10 bot match on
   TestingMap (force-a-map recipe in memory map-bots-testingmap.md), both locks, PerfProbe per service + the step total.
   Fix what goes over budget (specs); record the numbers either way.
2. BotConfig.QuirkFixes (R6-4, off): A/B it in the same bot playtest (stuck bots, grenade spam, spawn-protected targets).
   If it is clearly better and nothing breaks, turn it ON (the user's permission) with a row; else leave it off with
   the numbers.
3. Region-first matching (the plan's "Regions"): match players in the same region first and widen after a wait, behind
   QueueConfig switch, default OFF; spec with fake regions; the live two-region test is the user's.
4. server_match #50, the noclip part: a server check for movement through solid walls, behind a switch, default OFF,
   spec with fakes; leave the fall guard (designed) and the spawn token (live check) as they are.
Do NOT touch the shutdown path this round (ShutdownChain, the BindToClose part of Bootstrap): the new chat "soft
shutdown" owns it.

## B. New chat: "Dead code scan" (lead-type; instance removals are the lead's, backup first)
The audit's "Limits": its whole-game search for modules nothing requires was stopped (Studio dropped). Build the full
require graph from every LuaSourceContainer's Source (static requires, string paths, FindFirstChild / WaitForChild
chains, dynamic tables of names), plus what the TestRunner, DevTools, UiScreens binders and Loader load by convention.
List modules nothing reaches. For each: owner, size, why it looks dead, and a confidence. Then remove only the ones that
are certainly dead (no reader of any kind, not a spec / DevTools target, not a rollback copy, not in Drafts), after a
full backup to the log (pull pattern: lead/tools/pull_rollbacks.lua, tag AUDBK3) + a Version History save, then the full
suite filters of the owners. Leave every uncertain one in a list for the user. Owners must be told what went (CONTRACT
ownership table).

## C. New chat: "Soft shutdown" (owns ServerScriptService.Server ShutdownChain + a new SoftShutdown module; any
Bootstrap hunk is agreed with audit-server)
The update-day item: today a server closing for an update shows the notice and saves everyone (R2). Add the soft-shutdown
teleport the plan's "Update day" row asks about: on an update or developer shutdown, players on a LOBBY server are
teleported to a fresh server of the new version (TeleportAsync to the place, through the existing TeleportAdapter /
TeleportWatch), with the save flush first and a fallback to today's behaviour; match servers keep today's (their match
ends; players go back to a lobby). Behind a switch, default OFF; specs with fakes (BindToClose order, saves before the
teleport, the time budget shared with ShutdownChain's waits). The live test (publish while players are in) is the user's.

## D. New chat: "Own particle textures" (uses the roblox-weapon-vfx skill; ShotVfxConfig lines are this chat's for the
change, audit-gameplay told)
shared #41: three particle textures in ShotVfxConfig (lines ~98-100, 675-688) are other creators' assets. Make original
replacements in the same style (shape, alpha, size) as the ink look (memory: vfx-color, shot-vfx), upload them as the
user's own images (Studio MCP upload_image), wire the new ids behind a switch, default OFF, and leave side-by-side
screenshots (old vs new, in play) in reference/own_textures/ for the user. Recommend ON if they read the same.

## E. audit-gameplay (existing chat)
1. UpdateLog's sample card that promises a 3-second spawn shield: the game gives 1.6 s (PlayerConfig). Correct the
   number (it is placeholder text; the user replaces the cards with real notes). Row.
2. Tell "Own particle textures" anything it needs about ShotVfxConfig, and review its hunk.

## F. audit-hud-ui (existing chat), after round 7
client_ui_hud #10: the HUD / Settings teardown code for the four screens the audit names (no live path tears them down
today, so it is latent): build it with specs, no look or behaviour change.

## Lead
After A-F + round 7 + the leave queue: a fresh Studio, the full suite (Studio in front), [AUDSUM] + compare_sums (with
every new after folder), one playtest (leave queue, selector, a match), the progress page, memory.
