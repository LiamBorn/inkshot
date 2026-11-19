> Superseded 2026-11-12 ~15:10Z by CHANGES.md (the current record: outcomes, checksums, specs, runs). Kept as the working log.

# Per-finding outcomes (audit-lobby-ui) — filled as each lands; "staged" = built, not yet in Studio

## client_ui_lobby (46)
| id | sev | outcome | script(s) / spec |
|---|---|---|---|
| 1 | H | fixed | PartyScreen; spec Audit/Lobby/PartyCards |
| 2 | H | fixed | LobbyWalk; spec WalkerRetry |
| 3 | H | fixed | Showroom, Showroom.Range; spec RangeGuards (range path; the room path = same pattern, code-reviewed) |
| 4 | H | fixed | Showroom.Range; spec RangeGuards |
| 5 | H | no change needed (client) — audit-server verified: QueueCore HandleJoin/Join (unknown / not queueable / StudioOnly / match server / rotation / NotLeader / size / ready) + RankedService filter; ranked refused while storage is memory-only | - |
| 6 | H | no change needed (client) — audit-server verified PartyCore.JoinFromGameInvite needs a live GameInvite record (TTL, presence, privacy, size; used up) | - |
| 7 | M | fixed: 30 s watchdog in TELEPORTING... (restarted by Joining / Retry) -> TimedOut: teleport screen down (its failed wipe), banner cleared, Join works | MatchmakingModel, MatchmakingController; spec TeleportWatch |
| 8 | M | fixed: Done resets prepared / teleportShown and releases an uncovered wipe; with a reason the teleport screen goes (SetPhase Failed), without one (Studio trip / teleport going on) it stays for its owner | MatchmakingController; spec TeleportWatch |
| 9 | M | fixed: releaseWipe() wherever a wipe record was dropped (TeleportFailed both branches, the trip's Arrive); swap checks the model (no teleport screen over a search) | MatchmakingController; spec TeleportWatch |
| 10 | M | fixed: a leave with no Idle back in RequestTimeout (6 s) is sent once more (LeaveAgain), never after a confirmation or a new search | MatchmakingModel, MatchmakingController; spec TeleportWatch |
| 11 | M | no change needed (client) — audit-server: Kick / Promote NotLeader; Invite NotLeader unless MembersCanInvite; queue start NotLeader; a party change cancels a running search (PartyChanged) | - |
| 12 | M | staged: openRoom's HUD + room open in a pcall; on error roomOpen / roomBundle / cardBundle / RoomFromShop are undone and it returns false | LobbyController |
| 13 | M | staged: skin wears and favorites queued (latest value wins, one request a second each, drained by the step); a re-click of the skin just sent sends nothing; a refused wear clears it | LobbyController (Weapons binders + range go through LC's actions) |
| 14 | M | staged: one Roblox invite per friend per 5 s (GameInviteSpacing) | PartyController |
| 15 | M | staged (ShopFinal: 0.3 s per-key cooldown on OWNED / SOON); ShopPage part: TODO after the live pull | ShopFinal, ShopPage |
| 16 | M | staged: searchToken, older answers dropped | GiftPicker; spec GiftGuards |
| 17 | M | staged: Close keeps a send in flight; Open keeps it for SendHold (30 s) | GiftPicker; spec GiftGuards |
| 18 | M | staged: rowConnections cleared at each refill and in Destroy (internal; no spec) | GiftPicker |
| 19 | M | TODO (needs the live source) | MonetizationPackScreen |
| 20 | M | staged: gamepad A ignored while the Range frame is visible (no spec: needs real pad input) | GunPreviewScreen |
| 21 | M | staged: one PartyBlur (reused on Shown; Hidden removes every copy unless shown again) — no spec (needs Start / a client) | PartyController |
| 22 | M | staged: refreshFriends() from the step while shown (FriendsEvery 30 s); PlayerAdded / PlayerRemoving refresh the list while shown — no spec | PartyController |
| 23 | M | staged: _ctlBound set only after a good Bind (once-warn); SetCounters / Notice ignore a destroyed binder. ShopController has no Unbind (peer, archived): not added | ShopFinal |
| 24 | M | staged: skin cards that leave the grid are dropped (wire connections, 3-D picture, frame); gun cards stay cached | WeaponsScreenFinal |
| 25 | M | staged: Up / Down on an empty search return early | WeaponsScreenMin |
| 26 | M | skip: a boot-order change (start the lobby once LobbyScreen is bound) needs a live slow-boot check; LateScreens already binds late screens | - |
| 27 | M | staged: room Exit works in Opening / Open without frames; every Close during Opening is answered (room + range); range Exit re-arms in Opening; range OpeningTimeout 8 s finishes an open whose wipe never reveals | Showroom, Showroom.Range; spec RangeGuards (#27 tests) |
| 28 | M | staged: range saves / restores CameraType + FieldOfView; Showroom.Scene.restorePlan float tolerance (as Range.Scene). Atmospheres parked in the hall: skip (cleanStale relies on it; low likelihood) | Showroom.Range, Showroom.Scene |
| 29 | M | partly staged: MatchmakingController publish compares fields (no per-frame string / table). LobbyController's step: skip (perf refactor) | MatchmakingController |
| 30 | M | skip: per-frame rebuilds in HudCorner / HudPolished (write-on-change refactor; perf pass) | - |
| 31 | M | skip: per-frame lookups (cache-at-bind refactor; perf pass) | - |
| 32 | M | skip: Test Range per-frame work (perf pass) | - |
| 33 | M | skip: per-frame waste in walk / weapons / shop / stage (perf pass) | - |
| 34 | M | not a bug: UiFx handles are shared per button and self-destroy with the button (audit-hud-ui); the binders (WeaponsScreenFinal, StoreButtons, HudPolished, HudCorner) disconnect their own connections in Destroy | - |
| 35 | M | staged: Clear finishes gem flights with onEach; a Close ends via a timer when nobody steps the ink | ShopFinal.ShopInk |
| 36 | M | staged (PartyToast: no unbounded WaitForChild in Start); Loader / Bootstrap part = audit-gameplay's | PartyToast |
| 37 | L | skip: note only (Price / Owned fields unused by the request; removing needs every consumer checked) | - |
| 38 | L | TODO with the ShopPage pull (wheel gameProcessedEvent) | ShopPage |
| 39 | L | staged (LC: only the latest select timer sends); reason texts / range BUYING: note only | LobbyController |
| 40 | L | staged (deploy splatter dropped after EnterTimeout); LobbyView connections / map bounds: note only | LobbyController |
| 41 | L | staged: PartyToast.escape on names in RichText (toast + news) | PartyToast, PartyController |
| 42 | L | skip: code-built ScreenGuis without ScreenInsets (layout / template work) | - |
| 43 | L | staged (GamemodesController.lazy caches only successes, retries after 2 s); variant warnings / half-built Final binder: note only | GamemodesController |
| 44 | L | skip: note only (region label, GetTextSize / Enum.Font, deprecated fallback kept while the async call may be missing) | - |
| 45 | L | for the lead: parked designs (Hud, HudNew, HudCorner, WeaponsScreenV1/V2, WeaponShopScreenV1) — fix before any rollback or remove | - |
| 46 | L | staged (StoreButtons band tween destroyed with the handle); hard-coded copies: note (incl. Ranked level 100 vs RankedConfig.AntiFarm.MinLevel 5) | StoreButtons |

## client_ui_meta (mine)
| id | sev | outcome | script(s) / spec |
|---|---|---|---|
| 2 | H | server side = audit-server (filter free text); client unchanged | - |
| 3 | M | staged (D3): "Rig Next Crate" row not built outside Studio; server refusal = audit-server | DashView |
| 4 | M | TODO after the IC pull (peer, archived) | InventoryController |
| 5 | M | TODO after the ShopView pull (peer, archived) | ShopView |
| 6 | M | D5 approved: TODO when CrateConfig.finalOdds lands (InventoryScreenPages Contents + ShopPage gem confirm) | peers |
| 9 | M | skip (owner pick: Reduce Motion ignored) | - |
| 10 | M | staged: a refusal after the lock -> HUD Toast + error sound | EquipController |
| 11 | M | staged (EquipSender: pending cleared only when the fire went out; spec EquipSends); IC seen batch: TODO after pull | EquipSender, InventoryController |
| 12 | M | staged: the spawn waits (<= 2 s) for pending equip / saves | EquipController |
| 13 | M | skip: always-on steps (connect on Shown refactor; perf pass) | - |
| 14 | M | skip: whole-screen re-apply per frame (perf pass) | - |
| 16 | M | TODO after the InventoryScreenPages pull | InventoryScreenPages |
| 19 | M | staged: optimistic slider after drag end / D-pad step / send | DashView |
| 20 | M | staged: a declined title is remembered per entry (Overhead + Lobby); spec TitleDecline | OverheadTitles, LobbyTitle |
| 21 | M | skip: title render cost (perf / LOD work) | - |
| 22 | M | staged: RESET lets go after the Claim timeout; size / input handlers skip a hidden screen | PassController.Missions |
| 24 | M | skip: emote wheel touch sizes need a touch layout (design) | - |
| 26 | M | staged: Screen hidden when Missions is bound | PassController |
| 27 | L | note: admin gate replicated (server design; server checks every call) | - |
| 28 | L | staged (HudEntry direct-child lookups); DashView per-frame GetDescendants: note | HudEntry |
| 29 | L | staged: TitleRender destroys itself when its root goes | UI.Titles.TitleRender |
| 31 | L | skip: CrateShow SetLod (feature) / note | - |
| 32 | L | skip: coin chip uses the client sum (needs the server answer's balance field) / note | - |
| 33 | L | for the lead: dead rollback code inside live modules (EC v1 paths, Pages stand-ins, IC old view models) | - |
| 34 | L | skip: hard-coded catalogs in UI modules (move into configs = refactor) | - |
| 35 | L | skip: copied rate limits (read from Remotes = refactor) | - |
| 36 | L | note: EquipViewV5 has no on-screen Back (Backspace / pad B); phone = height < 500 | - |
| 37 | L | note only | - |
| 39 | L | note only (code-built UI exceptions) | - |
| 41 | L | for the lead: old binders (EquipViewV1-V3, InventoryScreenFinal, V1, Min) | - |
| 42 | L | for the lead: DevBridges in 13 controllers (Studio-only bridges; code ships) | - |
