# Live-vs-Studio audit, round 2 (2026-11-06)

User: "Now inspect all of the working features within Studio, and make sure it works in the actual game when its
published." This repeats the 2026-10-12 audit (`reference/live_audit_2026-10-12/`) on today's build.

## Method
- **Live client logs** since 10-21: four live sessions, aggregated in `live_log_errors.txt`. No script errors and no
  asset failures, apart from two avatar-item ids that fail everywhere.
- **Studio settings:**
  - Players.MaxPlayers is **60** (RotationConfig.MaxPlayers is 20); this was owed since 10-12.
  - StreamingEnabled is on.
  - `QueueConfig.Deployment.UseMocksInStudio = true`.
- **Four read-only audits.** Nothing was changed in Studio. Each has its own file:
  - `server_roles_matchmaking.md`
  - `money_data_progression.md`
  - `assets_permissions.md` (+ `asset_ids.json`, 1,511 ids)
  - `client_runtime_anticheat.md`
- **Live server errors were not read.** Creator Hub needs the user's login in the browser pane.
- **Still OK from 10-12:** every 10-12 fix is still in place, and every anti-cheat limit reads the live movement config.

## Live-only: confirmed (code fixes)
| # | Sev | Finding | Fix | Files |
|---|---|---|---|---|
| 1 | **H** | **Older servers erase new profile fields.** Gems, Missions and SkinByGun were added at v12 without a version bump. `ProfileSchema.reconcile` drops unknown fields, and every save writes the result back. Any server still on an older build that loads a newer profile wipes them on its first save; matchmaking hops make that reachable. | `reconcile` carries unknown fields through (forward-compatible). The user then publishes with **Migrate to Latest Update**. | ProfileSchema (`:67-85`, `:1145-1181`), ProfileManager `:868` |
| 2 | M | **The results LOBBY button does nothing on live Duel servers.** Menus is settings-only there, LobbyController is off, and MatchTripController's leave only works on vote servers. The player sits on the empty map ~18 s. | Route LOBBY to `RequestLeaveMatch` / the trip back on match servers. | Menus `:1773-1776`, MatchTripController `:752` |
| 3 | M | **The TEST BUNDLE card pops after every match.** Each trip back is a new client session; `joinPending` is per session. Live it shows an unbuyable SOON price and blocks hotkeys. | Skip it on a TeleportData "Return" arrival (and while its product id is 0). | LobbyController `:256`, MonetizationPackScreen.popDecision `:136-150` |
| 4 | M | **Every player downloads ~15,400 parked UI copies on each join.** `UiTemplateService.Relocate` moves all of `StarterGui.UI` to ReplicatedStorage, Drafts included (68 % of the UI; nothing reads it at runtime). Live join snapshot grew 2.3 s (10-20) → 18.9 s (11-07). | Move `Drafts` to ServerStorage in Relocate. | UiTemplateService `:82-98` |
| 5 | L | **A player at the anti-cheat Ignore level can't leave the match.** `RequestLeaveMatch` / `RequestMapVote` aren't in `Ignore.Allowed`. | Add them. | SecurityConfig `:282-291` |

## Live-only: suspected (fix cheaply or check)
| # | Sev | Finding | Plan |
|---|---|---|---|
| 6 | M | One MemoryStore read failure cancels the whole match (`RecordUnavailable`, no retry). | 3 tries with backoff (MatchPlaceReceiver `:738-746`). |
| 7 | M-L | A closed arcade server stays listed as an open match for up to 30 s (no Close at BindToClose; `pick` ignores `UpdatedAt`). A searcher sent there is bounced and loses the search. | Close in BindToClose, skip stale entries. **Overlaps the "Matchmaking player prioritization" session (OpenMatches).** |
| 8 | M | Honest players may be scored for "Flight" right after the server demotes their state (bots show it in Studio). | Reproduce in a playtest with enforcement on before changing anti-cheat. |
| 9 | M (data) | `RosterWait` 20 s < `LockWaitMax` 30 s: a slow lobby leave-save could keep a player out of the starting roster. | Check in a lag playtest; maybe align the waits. |
| 10 | — | The live 00:40 match printed only TIDEWATER PLAZA (no duel map). | **Likely benign:** if that match was TDM/CTF on Tidewater, the map didn't change. Needs the user: what mode was it? |
| 11 | M | Two **private** textures owned by nightycode on live maps: base stripe 120664693107851, TestingMap jump-pad arrows 112929180509646. They load for LiamBorn (group editor); a non-member is unchecked. | User: re-upload as the group, or test with a non-member account. |
| 12 | L | The 13 FPS-template sounds are private third-party audio (MintyUltra 1628829780). They loaded live for LiamBorn. | Test with a non-member; replace if refused. |

## Broken everywhere (cheap)
- `MapVotingScreenV2:1187-1201` preloads the 7 map pictures as bare strings, which always fail, so vote pictures pop in.
  Preload instances instead.
- UiPreload "(2 failed)" in the lobby: it keeps no ids. Log the failed ids (probably a bot's headshot).
- The loading screen's 6 s picture wait times out on first joins. Preload the visible screen first.
- Bots' avatar items 81504106 / 1668310 (and 15 moderated items) fail to load, giving untextured hats. These come from
  the friends' avatars bots wear.
- BotService builds the Tidewater and TestingMap nav graphs on match servers (wasted boot time).
- Custom-lobby actions aren't refused on match servers.

## Not bugs / decisions for the user
- **Robux:** every product id is 0 (TestBundle ×2, 3 gem packs, 48 daily deals = 53 developer products), so every
  price reads SOON live. Also, nothing spends Gems yet.
- **Ranked** uses an in-memory store live too (`UseDataStores = false`). It is unreachable live today; it needs a
  storage decision before ranked ships.
- Parties are lost on trips (plan D14); a solo QUIT lands in a random lobby; VIP-server players return to a public
  lobby.
- **First-person look follows each player's Roblox sensitivity** (yours is 0.84 live vs 1.0 in Studio). That is normal
  Roblox behaviour, so no change.

## Needs the user
1. Game Settings → Max Players **20** (owed since 10-12).
2. **Publish**, then Creator Hub → **Migrate to Latest Update** (shut down old servers) — needed for #1 and today's fixes.
3. Create the 53 developer products (or leave the Robux UI as SOON for now).
4. A join from an account **outside the group** (#11, #12, and the 1,118 UI images on LiamBorn's account).
5. Optional: sign in to roblox.com in the browser pane so the live server error report can be read.

## Status after the fixes (2026-11-07 ~03:20 UTC)
The user picked "All code fixes". Records:
- `fixes/CHANGES_lead.md` (#1, #5, #6)
- `fixes/lobby_button/CHANGES.md` (#2)
- `fixes/ui_join/CHANGES.md` (#3, #4, MapVoting preload, UiPreload ids)
- `reference/matchmaking/real_player_first/CHANGES.md` "Round 2" (#7, BotService match-server gate, custom-lobby
  refusal; done by the "Matchmaking player prioritization" session)

#10 is not a bug: the user's 00:40 match was TDM / CTF / FFA on Tidewater.

**Live-like playtest, 03:11–03:20 UTC** (Studio restarted first; 0.2 s IncomingReplicationLag; SecurityService
`EnforceInStudio` on via SetPolicyOverrides):

| # | Check | Result |
|---|---|---|
| 1 | Profile schema | The Studio profile loads at **v13** ("loaded profile [Existing] (schema v13 …)"). Specs Data 465 / 0. |
| 3 | TEST BUNDLE after a match | `[LobbyController] join bundle card skipped (TripBack)` with a Return arrival; card hidden. |
| 4 | Drafts | `ServerStorage.UITemplateDrafts` = 15,353; client `ReplicatedStorage.UITemplates` 7,190 descendants (was ~22.6k), no Drafts. |
| 2 | Duel results LOBBY on the match-server path (lobby keys unbound) | pressed 2 s into Results: RETURNING TO LOBBY +0.02 s, in the lobby +2.97 s (was ~18 s); server `user … leaves after the match (LOBBY)`. |
| 8 | Honest movement under lag + enforcement (run, jump, squid, slide) | level **Clean**, score 0 after decay; a few Low reports (ClockSkew, AimUpdate burst), peak 6.5. No would-be kicks. |
| — | First person in the duel | FirstPerson 1. |

Not exercised live (covered by specs): #5 (Ignore.Allowed), #6 (record read retries), #7 (stale open matches),
MapVoting preload.

**Still owed:**
- **The user:**
  - Max Players 20.
  - **Publish + Migrate to Latest Update.**
  - 53 developer products, or leave Robux as SOON.
  - A non-group account test (#11 nightycode private textures, #12 template sounds).
  - The optional Creator Hub sign-in.
- **Code, optional:**
  - L during Results on a Duel server still sends the refused RequestLeaveMatch (LOBBY works).
  - Re-queue a searcher bounced with NoMatchRecord.
  - The loading screen's 6 s picture wait / visible-first preload.
  - Bots' avatar items that 404 (untextured hats).

## The four optional leftovers, fixed too (2026-11-07 ~03:20–03:45 UTC; user: "Fix them")
| Leftover | Fix | Record | Verified |
|---|---|---|---|
| L during Duel results did nothing | `MatchHud:PressLobby` → `MatchTripController:LeaveAfterMatch()` in Ended / Results / Resetting on a match server (same route as LOBBY) | `fixes/lobby_button/CHANGES.md` round 2 | playtest: L 3 s into Results → `leaves after the match (LOBBY)`, in the lobby 1.6 s later |
| A searcher bounced from a closed match lost the search | the match server adds `Requeue = <playlist>` to "your match is not here" trips back; the lobby re-queues once save + client are ready | `fixes/requeue/CHANGES.md` | specs (Social/Teleport 28 / 0 …); can't happen in Studio's trip, live check owed |
| The loading screen's picture wait timed out | `UiPreload:Prioritize` / `UiScreens:PrioritizePreload`; LoadingController gates on the reveal's screens only | `fixes/ui_join/CHANGES.md` round 2 | playtest: `Pictures 46 in 0.7 s (LobbyScreen + loading art, 0 failed); 467 more in the background`, V2 line without "timed out" |
| Bots' broken hats (81504106 Brown Hair, moderated items) | `AvatarConfig.AssetVetting` deny list (18 ids) + a cached type check on built bot templates (`AvatarService.AssetVetting`) | `fixes/bot_avatars/CHANGES.md` | playtest: 20 bots, 1 accessory dropped, 0 "failed due to" lines (was 3 per session) |

## Published (2026-11-07 03:51:11 UTC, user: "Can u do it?" → Max Players + Publish + restart)
- **Published WIP as version 1385** (Studio File → Publish, clicked through System Events). The Studio log says
  "Published new changes in "WIP" to Roblox". It carries every fix in this file, plus the 11-06 bug batch.
- **Not done: Open Cloud scopes are not granted in Studio's Assistant MCP Permissions.**
  - `universe.place:write` is needed for Max Players. The place's serverSize is **50** per Open Cloud (Studio showed 60).
  - `universe:write` is needed for `universes/10768615314:restartServers` (= Migrate to Latest Update).
  - Either grant them and the lead retries, or do both in Creator Dashboard / Game Settings.
- **Not done by choice:** the 53 developer products (user: skip the bundle; products not picked). The Robux UI stays
  SOON.
- **Facts read via Open Cloud:** universe visibility **PRIVATE**; group 342089293; no developer products exist yet.
- 2026-11-07: the user deferred Max Players 20 and the server restart ("I'll do it later"). Both are still owed: Game
  Settings / Creator Dashboard, or grant `universe.place:write` + `universe:write` for WIP in Assistant → MCP
  Permissions and ask.
