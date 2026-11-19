# Round 6 item 0 (mid-round leave) — playtest notes (audit-hud-ui, 2026-11-14, studio f5befaa2)

## Playtest 1 (both locks 01:17:38-01:23:02Z): Quick TDM via the Studio trip
- Scripted weapon hits on the player came back `Blocked` (in the spawn base); used a sea death instead.
- Sea death, loadout (EquipScreen V5) open at +0.55 s. L pressed at +1.8 s (recorder on InputBegan):
  `processed=false`, no TextBox, GuiService.SelectedObject nil; MatchHud Inspect at the key: HudAllowed true,
  Splatted.Showing true, card LOBBY `Lit`, RespawnFlow phase `Dead`, EquipScreen enabled. 0.6 s later: LOBBY
  `Leaving`, row `Left`, History `leave:send ; leave:key ; lobby:left ; match:nil ; hidden ; ... rotation:Loading`:
  the player LEFT to the lobby with the loadout open.
- QuitCombatLock read 0 on this match (the trip's policy).

## Playtest 2 (both locks 01:28:28-01:34:26Z): the same, with a 5 s lock attempted
- L every 1 s (one user_keyboard_input train) across a scripted weapon splat outside the base; recorder logs the
  gates at each press and 0.6 s later.
- Run A (QuitCombatLock set in the same tick as the hit): press #1 at +0.76 s: LOBBY `Lit`, loadout open ->
  leave:send, leave:key, `Left`: left at once.
- Run B (QuitCombatLock 5 set well before; the client read 5): press at +0.18 s: LOBBY `Lit` again -> left at once.
- Why no lock: on the trip the CLIENT's ReplicatedStorage ServerRole reads "Match" (a client-side value; the server's
  reads "Lobby"), so MatchHud.isMatchServer() is true on the client and MatchHud.leaveLock sets no lock (by design:
  "A match server sets no lock"; the match server's own MatchMachine check refuses in-combat leaves).
- So on the trip a splatted player's L / LOBBY sends at once; with the loadout open it works (processed false, every
  PressDeathLobby gate true). The lead's "+0.6 s refused" there must be the SERVER's InCombat answer (row "In combat"),
  after which LobbyLeave goes Refused for 2 s and the card's SetLeave("refused") clears `_leavingAt` (SPAWN back): a
  press after the server's lock sends again (rate budget: Burst 2, 0.2/s).

## Not yet seen
- The CLIENT lock path (a lobby-server round: ServerRole not "Match"): L during the lock -> IN COMBAT, then L after the
  lock with the loadout open. Playtest 3 emulates it on the trip (client ServerRole set to "Lobby", QuitCombatLock 5).
- The lead's "+20 s still dead with the loadout open": CORRECTED by audit-server (R6-15): two deaths read as one. The
  trip's 2nd match was FFA on TestingMap (Delay 3 s: READY +3, automatic respawn +8 s; TDM 5 + 5 = 10 s; the 10.5 s figure
  is only the default Respawn.Time, which modes override). Both respawns came on time (Studio log: character loads at
  +8.3 s and ~+8 s); the +20 s read caught the second death's screens. No server hold.

## Playtest 4 (both locks 02:27:20-02:34:02Z): the leave queue's acceptance (LIVE since 02:15Z)
- Quick FFA via the Studio trip (TestingMap; server QuitCombatLock 0, client ServerRole "Match"), the client lock emulated as
  a lobby server has it (client ServerRole "Lobby", QuitCombatLock 5 set on the server before the splat).
- A weapon splat (bot hit, outside spawn) at server 1794623465.93: ready +3, respawn due +8 (...473.93).
- ONE L press (one user_keyboard_input: wait 6.2 s, then L): at client +3.90 s, LOBBY Locked (inside the lock).
- 0.5 s watcher: Locked until +2.88; at client +4.82 (= server lock end + 0.2, ...471.1): LOBBY Leaving, row Sending,
  last leave:send, RespawnFlow Covering (the leave's cover); later Left, rotation:Loading / Round: the lobby. The FFA
  respawn never came (the player left first). The countdown itself fell between two (sparse) samples.
