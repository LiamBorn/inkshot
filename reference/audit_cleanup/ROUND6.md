# Round 6: the rest of the list (2026-11-14 ~01:0xZ)

The user (01:0xZ): "Yes, fix it" (mid-round leaving) and "look at the plan and continue with what needs to be done open
up multiple chats/worktrees to keep going". Rounds 1-5 are done (progress page: 338 / 379; RELEASE_CHECKLIST.md). This
round takes the findings still "Later" or "For you" that code can move without the user: measure-first items get
measured on PC and fixed only if they cost; recommended fixes that players could notice go behind a switch whose
DEFAULT KEEPS TODAY'S BEHAVIOUR; design work, phone / gamepad / live-server checks and the user's hands-off LobbyHUD
files stay out. The target weapons and abilities line-up stays out (the user: "we'll do it later on").

Same rules as rounds 4-5 (CONTRACT.md): own files only, checksums, before/ after/, rollback gated on after-checksums,
records under "## Round 6" in your CHANGES.md, decision rows R6-n in DECISIONS_OVERNIGHT.md under "## Round 6", one
.studio_lock queue (shared with the Gamemode Selector build), at most 15 min a hold, both locks for a playtest. Studio:
f5befaa2-27c0-4fe1-844c-a13b7132aa41 (check with list_roblox_studios; restart only through the lead). Never publish.
When done: "<name>: round 6 done" to the lead with counts, checksums, specs and what the user owes.

## audit-hud-ui (FIRST: the user asked for this one)
0. Mid-round leaving (the lead's diagnosis, 14 Nov playtest): Settings says "Leave once splatted or after the round".
   On the death screen, L / Y / the card's LOBBY are refused inside the round's QuitCombatLock (5 s after the hit,
   MatchHud.leaveLock); after it, the respawn loadout (EquipScreen + EquipBackdropDim) is open over the death screen,
   so MatchHud.PressDeathLobby returns false (`_hudAllowed` false / the card not taking the key) and PressLobbyKey
   (LastPill "Inspect") does nothing: a splatted player can never leave mid-round. Seen: L at +0.6 s refused (lock),
   L at +5.8 s and +20 s nothing (EquipScreen up). The user's design (DeathScreenFinal: "LOBBY on L/Y"; the 5 s
   combat lock) wants L / Y / LOBBY to leave once the lock ends while the player is splatted, the loadout open or not.
   Fix it in your files (MatchHud, SplattedScreenV2 / Final), and if the Equip frame swallows the key, agree the
   hunk with audit-lobby-ui (EquipController / EquipViewV5 is theirs). Keep: the lock itself, the IN COMBAT shake,
   one press = one request, RETURNING TO LOBBY / the teleport cover. Spec the timing (lock end with the loadout open).
   Then check it in a short playtest (both locks): splat, wait out the lock, press L -> leaving starts.
1. client_ui_hud #33: a client-side vote cool-down behind a switch, default off (presses during the server's rate
   window are ignored, no error sound); spec.
2. client_ui_hud #23: Settings rows rebuild only when the device really changes (not on every mouse / pad flicker),
   behind a switch, default off; spec.

## audit-server
1. Measure first, on PC, in one short bot playtest (PerfProbe, both locks), and fix only what costs: server_match #47
   (bot navigation work per server step), #49 (per-splat overhead, uncleared turf cells, map-load order),
   server_meta #21 (the full-profile copy per update, timed on a real profile). Close each with its numbers otherwise.
2. Behind switches, default off (they change how bots play or need a live test): server_match #46 (the bot quirks:
   grenade cooldown, spawn-protected targets, pathing out of blocked zones), #37 (room and reconnect teleports go
   through the teleport retry / watch; the switch waits for the live two-player test). Specs + rows.
3. client_ui_meta #32, server half: the crate open answer carries the player's coin balance after the open, so the
   crate show's coin chip can stop guessing (tell audit-lobby-ui when it is live).
4. shared #8 (the featured discount badge from fixed numbers): build the live-price badge behind a switch, default off,
   if the Shop already has a per-player price it can read; else close with the reason (Managed pricing is off, so the
   config price IS the product's price) and say so in the row.

## audit-gameplay
1. client_gameplay #63: polls that have a signal (Changed / attribute / child signals) become signal-driven where the
   behaviour is identical; spec where it could drift; list the rest with reasons.
2. client_gameplay #69: deprecated features with an identical replacement (ScreenInsets for IgnoreGuiInset where the
   layout is the same, FontFace where the font and weight are the same); RenderStepped -> PreRender only where order
   does not matter (the render-step order notes in memory: particle slots step from PreRender). List the rest.
3. client_gameplay #39: the start-up cycles: a one-time warning naming any require cycle, and the list in CHANGES.

## audit-lobby-ui
1. The mid-round leave fix's Equip half, if audit-hud-ui asks (the loadout frame must let L / Y reach the death
   screen's LOBBY while the player is splatted).
2. client_ui_meta #31: the crate show skips its heavy effects at the low-detail tier, behind a switch, default off.
3. client_ui_meta #32, client half: the coin chip reads audit-server's balance field once it is live; the refusal
   wording stays the user's.
4. client_ui_lobby #26: simulate a slow boot in Studio (a delayed screen bind) and see whether starting the lobby once
   LobbyScreen is bound is safe; build it behind a switch, default off, if it is; else close with the result.

## lead
After everyone's round 6: a fresh Studio, the full suite (Studio in front), [AUDSUM] + compare_sums, one playtest of the
leave fix, the progress page, memory.
