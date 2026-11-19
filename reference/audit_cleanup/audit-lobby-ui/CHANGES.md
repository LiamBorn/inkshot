# audit-lobby-ui — "Audit fixes: lobby, party, shop UI" (2026-11-12)

Findings: `../findings/client_ui_lobby.md` (all 46) and `../findings/client_ui_meta.md` (every id except #1 #7 #8 #15 #17
#18 #23 #25 #30 #38 #40). Rules: `../CONTRACT.md`. Code lives only in Studio (WIP, placeId 116196356143708, Team Create).

**How every change was made.** Exact-string hunks in `tools/h_*.py` (D5: `tools/d5_*.py`). `tools/hunks.py` applies them
to `before/` (exact live copies, pulled through the Studio log with `tools/pull.lua` + `tools/unpull.py`, or from the
recovery copy at 14:39Z, checksums verified against the live place) and writes `after/` plus a checksum-gated push. In
Studio, `_G.ALU.push` (`tools/alu_helpers.lua`) checks the live checksum (h = (h*31 + byte) % 2^32) and length, applies
each hunk once (it must match exactly once), checks the result's checksum, compiles it with `loadstring`, checks
`--!strict`, then `ScriptEditorService:UpdateSourceAsync`. Batches: `push/batch_A..H.lua`. Specs: `specs/` = the sources
installed as `ServerStorage.Tests.Audit.Lobby.<Name>.spec` (Archivable). Rollback: `rollback.lua` (below).

## Report

Round 7 (2026-11-14 04:39-04:46Z; "## Round 7" below): the phone / touch findings (client_ui_lobby #42, client_ui_meta
#24, #36, the lobby screens of #8) are LIVE in WIP behind six attribute switches, all OFF (the look is the user's);
previews for the user in `round7/`; Audit/Lobby/TouchSafe 8 / 0 + six pinned groups 141 / 0. Measured on the way: a
ScreenGui with IgnoreGuiInset = true is already DeviceSafeInsets, so the code-built guis were never under a notch.
`rollback_r7.lua` runs FIRST.

Round 6 (2026-11-14 01:43-01:49Z; "## Round 6" below): client_ui_meta #31 (crate shows at the low-detail tier, switch
`CrateController.LiveLod` OFF; the card writes on change), #32 client half (the coin chip reads the server's Balance) and
client_ui_lobby #26 (the early lobby start, attribute `StartEarly` OFF, measured safe in a slow-boot playtest) are LIVE
in WIP, not published; 3 new specs + 6 pinned spec groups 84 / 0; the leave fix's Equip half was not asked for.
`rollback_r6.lua` runs FIRST (before the Gamemode Selector's and this session's `rollback.lua`).

Status (2026-11-13 06:21Z): everything is LIVE in WIP (not published): the findings below, batch H, D5 (22:33Z),
BalanceFull, the Modular items (batches A 03:57Z, C 04:1xZ, B 04:34Z; skips with reasons in "Modular"), the overnight
decisions (row 9's Party icon 04:20Z), `DevTools.LaunchCheck` and the dead-specs triage (41 lines: 3 dead fallbacks
fixed 06:20Z, 7 rollback paths kept, 30 runtime-made, LobbyHudMissions left alone) and the skips re-read (2 real bugs
fixed 06:48Z: lobby#39's range BUY line, meta#37's BACK job). Kept: the user's 12:30Z picks. `rollback.lua` covers 57
scripts; all 57 were at their after-checksums at 06:48Z. The final playtest passed (the lead, 11-13); owed: the Party
plates' art on the client (the user: Creator Dashboard), then the user's publish.

| list | fixed | no change needed / not a bug | skip (perf, owner pick, design, note only) | for the lead | staged |
|---|---|---|---|---|---|
| client_ui_lobby (46) | 34 (some partly: the rest is a skip noted per id; #37 in Modular; #39's range part 11-13) | 4 (#5 #6 #11 server-verified, #34) | 7 | 1 (#45: kept, the user's pick 12:30Z) | — |
| client_ui_meta (31 mine) | 17 (#6 = D5, LIVE 22:33Z; #34 #35 in Modular; #37 part 11-13) | 2 (#2, #27) | 9 (7 skips + 2 notes) | 3 (#33 #41 #42: kept, the user's pick 12:30Z) | — |

(2026-11-13 06:48Z: every remaining skip with its reason is in "Skips re-read" below.)

### High (6)
| id | outcome |
|---|---|
| client_ui_lobby#1 | **fixed** — PartyScreen: each invite card keeps its click connection on its own record; `releaseCard` disconnects it, destroys the card's fade NumberValue and the card, on a new list, a tab switch and Destroy; cards are no longer in `self.Created`. Spec Audit/Lobby/PartyCards (20 cards shown + removed, x2 tab switches, Destroy: connection / Created / grid counts unchanged, the click still reaches Invite). |
| client_ui_lobby#2 | **fixed** — LobbyWalk: a failed (or nil) display puppet is remembered on the walker; `resolve()` builds again only after `Tuning.PuppetRetry` = 2 s, at most `Tuning.PuppetTries` = 5 times, one warning per walker; a new look / combatant still rebuilds at once. Spec WalkerRetry (5 builds and 1 warning in 30 s at 60 fps, was 1800 / 1800). |
| client_ui_lobby#3 | **fixed** — Showroom (room) and Showroom.Range: a render step that throws calls `emergencyClose()` in Opening / Open (camera, mouse and input back, ExitRequested); a failed range build closes at once. Spec RangeGuards (range path; the room path is the same 4-line pattern, code-reviewed). |
| client_ui_lobby#4 | **fixed** — Showroom.Range: the open wipe's `covered()` returns at once when the session was destroyed or is no longer "Opening". Spec RangeGuards. |
| client_ui_lobby#5 | **no change needed (client)** — audit-server verified the server refuses unknown / not-queueable / StudioOnly ids, match servers, rotation, NotLeader, size and ready (QueueCore HandleJoin / Join, RankedService). |
| client_ui_lobby#6 | **no change needed (client)** — audit-server verified `PartyCore.JoinFromGameInvite` needs a live GameInvite record (TTL, presence, privacy, size; used up). |

### client_ui_lobby — every id
| id | sev | outcome | script(s) / spec |
|---|---|---|---|
| 1–6 | H | see above | |
| 7 | M | fixed: 30 s watchdog in TELEPORTING (restarted by Joining / Retry) → TimedOut: the teleport screen goes (its failed wipe), the banner clears, Join works | MatchmakingModel, MatchmakingController; spec TeleportWatch |
| 8 | M | fixed: Done resets prepared / teleportShown and releases an uncovered wipe; with a reason the teleport screen goes (Failed), without one it stays for its owner | MatchmakingController; TeleportWatch |
| 9 | M | fixed: `releaseWipe()` wherever a wipe record was dropped (TeleportFailed both branches, the trip's Arrive); the swap checks the model | MatchmakingController; TeleportWatch |
| 10 | M | fixed: a leave with no Idle back within RequestTimeout (6 s) is sent once more (LeaveAgain), never after a confirmation or a new search | MatchmakingModel, MatchmakingController; TeleportWatch |
| 11 | M | no change needed (client): audit-server verified Kick / Promote / Invite / queue start leader rules, and a party change cancels a search | - |
| 12 | M | fixed: openRoom's HUD + room open run in a pcall; on error roomOpen / roomBundle / cardBundle / RoomFromShop are undone and it returns false | LobbyController |
| 13 | M | fixed: skin wears and favourites are queued (latest wins, one request a second each, drained by the step); a re-click of the skin just sent sends nothing; a refused wear clears it | LobbyController (the Weapons binders and the range go through its actions) |
| 14 | M | fixed: one Roblox invite per friend per 5 s (GameInviteSpacing) | PartyController |
| 15 | M | fixed: 0.3 s per-price cooldown on OWNED / SOON answers — ShopFinal (pushed), ShopPage (batch H) | ShopFinal, ShopPage |
| 16 | M | fixed: searchToken, older lookups dropped | GiftPicker; spec GiftGuards |
| 17 | M | fixed: Close keeps a send in flight; a reopen keeps it for SendHold (30 s) | GiftPicker; GiftGuards |
| 18 | M | fixed: the rows' connections are let go at each refill and in Destroy (internal; no spec) | GiftPicker |
| 19 | M | fixed: the bundle card's idle loops stop when the gui goes off; the countdown pulse stops with the close | MonetizationPackScreen |
| 20 | M | fixed: gamepad A ignored while the Range frame is visible (no spec: real pad input) | GunPreviewScreen |
| 21 | M | fixed: one PartyBlur (reused on Shown; Hidden removes every copy unless shown again) | PartyController |
| 22 | M | fixed: the friends list refreshes from the step while shown (every 30 s) and on PlayerAdded / PlayerRemoving | PartyController |
| 23 | M | fixed: `_ctlBound` only after a good Bind (warn once); SetCounters / Notice ignore a destroyed binder (ShopController has no Unbind: not added, peer) | ShopFinal |
| 24 | M | fixed: skin cards that leave the grid are dropped (connections, 3-D picture, frame); gun cards stay cached | WeaponsScreenFinal |
| 25 | M | fixed: Up / Down on an empty search return early | WeaponsScreenMin |
| 26 | M | skip: a boot-order change needs a live slow-boot check (LateScreens already binds late screens) | - |
| 27 | M | fixed: room Exit works in Opening / Open without frames; every Close during Opening is answered (room + range); range Exit re-arms in Opening; range OpeningTimeout 8 s finishes an open whose wipe never reveals | Showroom, Showroom.Range; RangeGuards (#27 tests) |
| 28 | M | fixed (part): the range saves / restores CameraType + FieldOfView; Showroom.Scene.restorePlan compares with a float tolerance. Skip: the Atmospheres parked in the hall (cleanStale relies on them) | Showroom.Range, Showroom.Scene |
| 29 | M | fixed (part): MatchmakingController's publish compares fields (no per-frame string / table). Skip: LobbyController's step (perf pass) | MatchmakingController |
| 30 | M | skip: peer build in progress (the LobbyHUD Missions Panel session edits LobbyScreen.HudPolished; the lead, 2026-11-12 ~22:00Z). Was already a skip: per-frame rebuilds in HudCorner / HudPolished (write-on-change refactor, perf pass) | - |
| 31–33 | M | skip: per-frame lookups, the Test Range, walk / weapons / shop / stage (write-on-change and cache-at-bind refactors: a perf pass) | - |
| 34 | M | not a bug: UiFx handles are shared per button and self-destroy with it (checked with audit-hud-ui); the binders disconnect their own connections in Destroy. Its HudPolished / HudCorner parts: no change, and none now (peer build in progress) | - |
| 35 | M | fixed: Clear finishes gem flights with onEach (ShopInk); the screen's close clears what is left of the ink when it finishes, also when nobody steps the screen (ShopFinal._finishClose). Round 1 had put a timer in ShopInk, which its own spec forbids ("runs only from Step"): Shop/ShopInk failed 1 test at 21:41Z; round 2 (21:45Z) moved it to the binder | ShopFinal.ShopInk, ShopFinal |
| 36 | M | fixed (part): PartyToast has no unbounded WaitForChild in Start. The Loader / Bootstrap part is audit-gameplay's | PartyToast |
| 37 | L | skip: note only (Price / Owned fields unused by the request; removing needs every consumer checked) | - |
| 38 | L | fixed (the wheel part, batch H): no page scroll under Roblox's purchase prompt (ShopPage passes WheelBlocked = its purchase record in Phase "Prompt"; ShopLayout._wheelOk honours it). Not a bug: the layouts' input connections end in Destroy, which ShopPage calls. Skip: per-frame closures in `_render` (perf pass) | ShopPage, ShopLayout; spec ShopWheel |
| 39 | L | fixed (part): only the latest select timer sends (LobbyController); **2026-11-13 06:48Z (skips re-read)**: the range's BUY says "Please wait a moment" (error cue) instead of "BUYING..." when the lobby dropped the press (its purchase spacing / a failed send left it Idle). Note: reason texts; the exact-equality "saved" check (speculative: needs the server's loadout normalization read) | LobbyController, Showroom.Range; Lobby/TestRange (new case) |
| 40 | L | fixed (part): the deploy splatter is dropped after EnterTimeout. Note: LobbyView connections / map bounds | LobbyController |
| 41 | L | fixed: `PartyToast.escape` on names in RichText (toast + news) | PartyToast, PartyController |
| 42 | L | skip: code-built ScreenGuis without ScreenInsets (layout / template work) | - |
| 43 | L | fixed (part): GamemodesController's lazy require caches only successes and retries after 2 s. Note: variant warnings, the half-built Final binder | GamemodesController |
| 44 | L | skip: peer build in progress for the HudCorner / HudPolished parts (the LobbyHUD Missions Panel session); the rest note only (region label, GetTextSize / Enum.Font, the deprecated fallback kept while the async call may be missing) | - |
| 45 | L | **kept (the user's pick 12:30Z)**: parked designs (Hud, HudNew, HudCorner, WeaponsScreenV1 / V2, WeaponShopScreenV1) stay as parked rollbacks; fix before switching back to one | - |
| 46 | L | fixed (part): the StoreButtons band tween is destroyed with its handle. Note: hard-coded copies (incl. Ranked level 100 vs RankedConfig.AntiFarm.MinLevel 5) | StoreButtons |

### client_ui_meta — mine
| id | sev | outcome | script(s) / spec |
|---|---|---|---|
| 2 | H | no change needed (client): the free-text filter is server side (audit-server) | - |
| 3 | M | fixed (D3): the "Rig Next Crate" row is not built outside Studio; the server refusal is audit-server's | DashView |
| 4 | M | fixed (batch H): an open / a use waits ResultTimeout × PaidWaitFactor (3 → 30 s) before "Try again" | InventoryController |
| 5 | M | fixed (batch H): a real product's button shows only the store's price (PriceRobux) or "R$ —"; the catalog's ListPrice only for a Studio test purchase | ShopView |
| 6 | M | **fixed (D5, approved by the user via the lead)** — LIVE 22:33Z, see "D5" | InventoryModel, InventoryMotion, ShopView, ShopPage; spec CrateOdds |
| 9 | M | skip: owner pick (Reduce Motion stays ignored) | - |
| 10 | M | fixed: a refusal after the lock → HUD Toast + error sound | EquipController |
| 11 | M | fixed: EquipSender clears pending only when the fire went out (spec EquipSends); InventoryController's seen-marks batch goes back to the queue when its fire fails (batch H) | EquipSender, InventoryController |
| 12 | M | fixed: the spawn waits (≤ 2 s) for pending equip / saves | EquipController |
| 13, 14 | M | skip: always-on steps / whole-screen re-apply per frame (perf pass) | - |
| 16 | M | fixed (batch H): a wheel notch another screen took (gameProcessed) away from the card board no longer turns the pages; over the cards it still does | InventoryScreenPages |
| 19 | M | fixed: optimistic slider value after a drag end / D-pad step / send | DashView |
| 20 | M | fixed: a declined title is remembered per entry (overhead + lobby) | OverheadTitles, LobbyTitle; spec TitleDecline |
| 21 | M | skip: title render cost (perf / LOD work) | - |
| 22 | M | fixed: RESET lets go after the Claim timeout; size / input handlers skip a hidden screen | PassController.Missions |
| 24 | M | skip: emote wheel touch sizes need a touch layout (design) | - |
| 26 | M | fixed: the old Screen is hidden when Missions is bound | PassController |
| 27 | L | not a bug: the admin gate is replicated by design; the server checks every call | - |
| 28 | L | fixed (part): HudEntry uses direct-child lookups. Note: DashView's per-frame GetDescendants | HudEntry |
| 29 | L | fixed: TitleRender destroys itself when its root goes | UI.Titles.TitleRender |
| 31, 32, 34, 35 | L | skip: CrateShow SetLod (feature); the coin chip's client sum (needs a balance field in the answer); hard-coded catalogs in UI modules; copied rate limits (refactors) | - |
| 37 | L | **fixed (part), 2026-11-13 06:48Z (skips re-read)**: BACK's close belongs to the show that scheduled it (a hide inside CloseDelay left the job, and it closed the next show at its first step). Rest note only: Xbox glyphs (device), `Tiers = 19`, the panel's own "Done!" sum, the banner's "<coins> Coins" wording, cosmetic jobs (ink / sounds) after a hide | PassController.Missions; spec MissionsBackJob |
| 36, 39 | L | skip: note only (EquipViewV5 has no on-screen Back: Backspace / pad B, phone = height < 500; code-built UI exceptions) | - |
| 33 | L | **kept (the user's pick 12:30Z)**: rollback code inside live modules (EquipController v1 paths, Pages stand-ins, InventoryModel's old view models) stays with the parked rollbacks | - |
| 41 | L | **kept (the user's pick 12:30Z)**: old binders EquipViewV1–V3, InventoryScreenFinal, InventoryScreenV1, InventoryScreenMin stay as parked rollbacks | - |
| 42 | L | **kept (the user's pick 12:30Z)**: Studio-only DevBridges in 13 controllers (ShopController, EquipController, PassController, QuestController, MissionsController, UiScreens, EmoteController, InventoryController, CrateController, UpdateListController, AdminController, AdminDashboardController, TitleController) and their spec hooks stay as dev tools | - |

## D5 — per-skin crate odds (LIVE in WIP 22:33Z, my second window 22:29–22:4xZ)
The user's decision (via the lead): show each skin's chance + the duplicate refund on the gem-buy confirm, and bring the
crate pop-up's odds back through the EXISTING Contents switch / CONTENTS button, from `CrateConfig.finalOdds` (audit-server,
live at 3158166577: `{ SkinId, ItemId, Name, Tier, Percent }` per skin, Percent 0..100, roll order; `refundOf(crateId)`
coins: StreetPaint 750, NeonArcade 1,500, CosmicVault 3,000, KoiCrate 2,500). No new design: the texts were sized in
Studio first (`push/d5_fit.lua`, 22:31Z; every label is TextScaled, so a longer text shrinks rather than overflows). My
first texts would have shrunk to ~25–80 % ("ODDS · DUPLICATE +3,000 COINS" in a 26 px title, "Common · 4 × 8.75%" at 1.7×),
so they were changed before landing:
- `InventoryMotion.Pages.Contents = true` — reverses the user's 11-11 removal on purpose (dated comment; `false` = the 11-11 look).
- `InventoryModel.finalTiers` — tier rows from finalOdds (a tier's chance = its skins' rows added up); the row's skins line
  reads **"8.75% each · 1/4 owned"** (0.99 of the label at full size; one skin: "1 skin · 1 owned" as before; new fields
  Each / EachText). Without finalOdds nothing changes.
- `ShopView.confirmOf` — the confirm's tier rows from finalOdds (Percent = the tier's sum, Skins, Each) + `Refund = refundOf`.
- `ShopPage._fillConfirm` — a row reads **"Common ×4"** (0.98 of its label; "Legendary ×2" / "Uncommon ×3" shrink to ~85 %)
  with **each skin's chance in the % column** ("8.75%", 0.96–1.09); the bar stays the tier's share; the sub-line gains
  **" · duplicate +3,000 coins"** ("Epic · Weapon Skin Crate · duplicate +3,000 coins" = 0.99 of the line); the "ODDS"
  title stays as designed. Rows without Skins / Each and a confirm without Refund read as before.
- With it (same window): client_ui_lobby#35 for the LIVE shop (ShopPage.ShopInk's Clear with onEach, ShopPage._finishClose
  clears the ink), the same two fixes as ShopFinal's.
- Spec Audit/Lobby/CrateOdds (for every crate: shown odds add up to 100 and equal finalOdds per tier and per skin, the
  pop-up's five rows, the confirm's rows + refund, CONTENTS on); updated: Inventory/InventoryPagesLead (CONTENTS on),
  Inventory/InventoryModelFinal (the skins lines), Inventory/InventoryPages (its 11-11 tests run CONTENTS off through the
  switch; + one D5 test on the Pages binder).
- Not checked on screen: the pop-up / confirm at PC, phone and console sizes, and the CONTENTS toggle in play.

## Scripts changed (before → after checksum (bytes); several rounds in order)
| script | checksums | state | hunks | peer (owner) |
|---|---|---|---|---|
| AdminDashboardController.DashView | 1817515672 (54762) → 2901984627 (55415) | pushed | h_dashview_1.py |  |
| AdminDashboardController.HudEntry | 302342564 (11201) → 4108808300 (11425) | pushed | h_hudentry_1.py |  |
| EquipController | 3845528662 (64909) → 644555213 (66309) | pushed | h_equipctl_1.py |  |
| EquipController.EquipSender | 1911824439 (5881) → 3318735829 (6181) | pushed | h_equipsender_1.py |  |
| GamemodesController | 3510693897 (45678) → 2984489573 (46104) | pushed | h_gamemodes_1.py |  |
| LobbyController | 3139991 (142348) → 4112291046 (144562) → 4011263004 (145303) | pushed | h_lobbyctl_1.py, h_lobbyctl_2.py |  |
| LobbyController.GiftPicker | 2297447381 (29316) → 160313234 (30635) | pushed | h_giftpicker_1.py | Shop v2 (archived) |
| LobbyController.LobbyWalk | 387180914 (56836) → 4138629143 (58162) | pushed | h_lobbywalk_1.py |  |
| LobbyController.Screens.GunPreviewScreen | 2338744158 (64055) → 1282881401 (64433) | pushed | h_gunpreview_1.py |  |
| LobbyController.Screens.MonetizationPackScreen | 3225446610 (31486) → 2991415602 (32152) | pushed | h_monetization_1.py |  |
| LobbyController.Screens.ShopFinal | 1291303652 (110434) → 747218118 (111145) → 1323919180 (111249) | pushed (round 2 21:45Z) | h_shopfinal_1.py, h_shopfinal_2.py |  |
| LobbyController.Screens.ShopFinal.ShopInk | 2790280724 (63572) → 3274991487 (64020) → 2322415690 (63653) | pushed (round 2 21:45Z) | h_shopink_1.py, h_shopink_2.py |  |
| LobbyController.Screens.WeaponsScreenFinal | 692775009 (150318) → 1846394097 (151257) | pushed | h_weaponsfinal_1.py |  |
| LobbyController.Screens.WeaponsScreenMin | 4089551258 (64328) → 1380817795 (64463) | pushed | h_weaponsmin_1.py |  |
| LobbyController.Showroom | 2765481810 (44569) → 1206242463 (44872) → 4254872187 (45262) | pushed | h_showroom_1.py, h_showroom_2.py |  |
| LobbyController.Showroom.Range | 4055669496 (51295) → 3088180305 (52012) → 1661687263 (52786) → 1998141081 (53477) → 1826865586 (53847) | pushed (last round 06:48Z, skips re-read) | h_range_1.py, h_range_2.py, h_range_3.py, sk_range_4.py | camera view (session gone; lead OK 12:44Z) |
| LobbyController.Showroom.Scene | 1720185867 (11185) → 3039378933 (11845) | pushed | h_showroomscene_1.py |  |
| LobbyController.StoreButtons | 1036978652 (30934) → 3731087062 (31180) | pushed | h_storebuttons_1.py |  |
| MatchmakingController | 478856090 (42392) → 587261630 (44458) → 4105396933 (44825) | pushed | h_mmctl_1.py, h_mmctl_2.py |  |
| MatchmakingController.MatchmakingModel | 960258555 (28839) → 1815290092 (30163) | pushed | h_mmmodel_1.py |  |
| PartyController | 371200662 (28733) → 1100401365 (30612) | pushed | h_partyctl_1.py |  |
| PartyController.PartyScreen | 3906306488 (38856) → 4079468230 (39532) | pushed | h_partyscreen_1.py |  |
| PartyController.PartyToast | 4202376120 (21188) → 677149352 (22262) | pushed | h_partytoast_1.py |  |
| PassController | 3912319894 (47267) → 3109356763 (47529) | pushed | h_passctl_1.py |  |
| PassController.Missions | 993737534 (160208) → 2104072318 (160743) → 2857012143 (161087) | pushed (last round 06:48Z, skips re-read) | h_missions_1.py, sk_missions_2.py |  |
| TitleController.LobbyTitle | 3260824201 (12720) → 3936659872 (13022) | pushed | h_lobbytitle_1.py |  |
| TitleController.OverheadTitles | 1850660683 (16628) → 2761626106 (16930) | pushed | h_overhead_1.py |  |
| Client.UI.Titles.TitleRender | 2760056980 (11396) → 2382384731 (11639) | pushed | h_titlerender_1.py |  |
| InventoryController | 3103968657 (69008) → 625826131 (69531) | pushed 21:37Z (batch H) | h_invctl_1.py | FinalInventory (archived) |
| InventoryController.InventoryScreenPages | 500406419 (209491) → 984092272 (210100) | pushed 21:37Z (batch H) | h_invpages_1.py | FinalInventory (archived) |
| LobbyController.Screens.ShopPage | 1931930907 (202617) → 1349160100 (203090) | pushed 21:37Z (batch H) | h_shoppage_1.py | Shop v2 (archived) |
| LobbyController.Screens.ShopPage.ShopLayout | 202144911 (85466) → 40560562 (85699) | pushed 21:37Z (batch H) | h_shoplayout_1.py | Shop v2 (archived) |
| ShopController.ShopView | 767975817 (61249) → 336913588 (61424) | pushed 21:37Z (batch H) | h_shopview_1.py | Shop v2 (archived) |
| InventoryController.InventoryModel | 1487688645 (64642) → 1765343080 (66735) | pushed 22:33Z (D5) | d5_invmodel_1.py | FinalInventory (archived) |
| InventoryController.InventoryMotion | 434867023 (28162) → 74905198 (28388) | pushed 22:33Z (D5) | d5_invmotion_1.py | FinalInventory (archived) |
| LobbyController.Screens.ShopPage (round 2) | 1349160100 (203090) → 1279654485 (204050) | pushed 22:33Z (D5) | d5_shoppage_2.py | Shop v2 (archived) |
| ShopController.ShopView (round 2) | 336913588 (61424) → 4220906053 (62657) | pushed 22:33Z (D5) | d5_shopview_2.py | Shop v2 (archived) |
| ShopController.ShopView (round 3, BalanceFull) | 4220906053 (62657) → 1860536681 (62826) | pushed 2026-11-13 03:47Z | w3_shopview_3.py | Shop v2 (archived) |
| LobbyController.Screens.ShopPage (round 3, #35 live shop) | 1279654485 (204050) → 272975067 (204154) | pushed 22:33Z (D5 window) | d5_shoppage_3.py | Shop v2 (archived) |
| LobbyController.Screens.ShopPage.ShopInk (#35 live shop) | 4010097040 (72472) → 1046524508 (72553) | pushed 22:33Z (D5 window) | d5_shoppageink_1.py | Shop v2 (archived) |
| ServerStorage.Tests.Inventory.InventoryController.spec | 1120322482 (60536) → 840983222 (61130) | pushed 21:37Z (batch H) | h_spec_invctl_1.py | FinalInventory (archived) |
| ServerStorage.Tests.Shop.ShopController.spec | 1789950834 (43820) → 1120981765 (44094) | pushed 21:37Z (batch H) | h_spec_shopctl_1.py | Shop v2 (archived) |
| ServerStorage.Tests.Inventory.InventoryPagesLead.spec | 3504070532 (13850) → 799166585 (13932) | pushed 22:33Z (D5) | d5_spec_pageslead_1.py | FinalInventory (archived) |
| ServerStorage.Tests.Inventory.InventoryModelFinal.spec | 3090528700 (14429) → 4180445217 (14534) | pushed 22:33Z (D5) | d5_spec_modelfinal_1.py | FinalInventory (archived) |
| ServerStorage.Tests.Inventory.InventoryPages.spec | 2153243924 (43265) → 4254121698 (44396) | pushed 22:33Z (D5) | d5_spec_pages_1.py | FinalInventory (archived) |
| ServerStorage.Tests.Lobby.PassScreen.spec | 1917801364 (21397) → 3339851049 (21444) | pushed 06:20Z (dead specs) | ds_passscreen_1.py |  |
| ServerStorage.Tests.Lobby.GamemodesScreen.spec | 2484470508 (28603) → 1600430867 (28603) | pushed 06:20Z (dead specs) | ds_gamemodes_1.py |  |
| ServerStorage.Tests.Lobby.GamemodesMinimal.spec | 2880579065 → 394589777 (overnight) → 1239695572 (33572) | pushed 06:20Z (dead specs) | ov_spec_gamemodes_1.py, ds_gmmin_2.py |  |
| ServerStorage.Tests.Lobby.TestRange.spec | 136385188 (26151) → 38401159 (28183) | pushed 06:46Z (skips re-read) | sk_spec_testrange_1.py | FinalWeapons wf-specs (archived) |

**Existing specs updated because a fix changes what they pin (each says why in a dated comment):**
Inventory/InventoryController (meta#4: the open / use timeout tests step past ResultTimeout × PaidWaitFactor and also
check the request is still pending at 10 s); Shop/ShopController (meta#5: the real products of its empty-store world read
`ShopView.NoPriceText` — 5 expectations; the store-price and Studio-test checks are unchanged); the three D5 ones above.

Paths: `StarterPlayer.StarterPlayerScripts.Client.Controllers.<script>` (TitleRender: `StarterPlayer.StarterPlayerScripts.Client.UI.Titles.TitleRender`).
After the 14:27Z Studio close: the 14:39Z recovery copy (lead's dump `../lead/recovery/scripts_1427Z.json`) has all 28
pushed scripts and all 7 specs at the checksums above; batch H's 5 scripts and D5's sources are at their before checksums.
Live re-check in my window after the 21:06Z reopen (studio 1402ce96-…, lock 21:34:51Z): 35 / 35 at their after checksums
(28 scripts + 7 specs); then batch H (7 pushes) landed at 21:37Z, every live checksum as above; ShopWheel.spec created.

## Specs (ServerStorage.Tests.Audit.Lobby, Archivable)
| spec | sum (bytes) | covers |
|---|---|---|
| PartyCards.spec | 1637382603 (6164) | lobby#1 |
| WalkerRetry.spec | 2253264659 (3439) | lobby#2 |
| RangeGuards.spec | 3057685523 (11558) | lobby#3 #4 #27 |
| TeleportWatch.spec | 526825409 (12945) | lobby#7 #8 #9 #10 |
| EquipSends.spec | 3901117424 (2455) | meta#11 (EquipSender) |
| TitleDecline.spec | 1521112951 (4440) | meta#20 |
| GiftGuards.spec | 413651755 (3862) | lobby#16 #17 |
| ShopWheel.spec | 3116509187 (2514) | lobby#38 (installed 21:37Z) |
| CrateOdds.spec | 4279293404 (6542) | D5 / meta#6 (installed 22:34Z) |
| MissionsBackJob.spec | 1558417643 (3632) | meta#37's job part (installed 2026-11-13 06:46Z) |

### Runs (Edit, filtered, one at a time)
Before the 14:27Z close: Audit/Lobby 35 / 0; Lobby/TestRange 22 / 0; Lobby/Showroom 63 / 0; Lobby/Weapons 227 / 0;
Lobby/StoreButtons 7 / 0; Lobby/BundleCard 13 / 0; Lobby/ShowcaseHud 12 / 0; Lobby/PreviewInput 12 / 0; earlier (12:46–12:54Z,
before batches A–G) Lobby/Lobby 175 / 2 (Lobby/LobbySpawnShine timing at ~14 fps; neither script is touched here),
Lobby/Match 62 / 0, Social/PartyClientR2 16 / 0, Lobby/Gamemodes 48 / 0.
After the restart (my window, studio 1402ce96-…, 21:37–21:40Z, batch H in): Audit/Lobby 39 / 0 (8 specs, ShopWheel
included); Shop/ShopPage 45 / 0 (ShopPage + ShopPageLayout); Shop/ShopController 40 / 0 (+ ShopControllerPage);
Inventory/InventoryController 46 / 0; Inventory/InventoryPages 51 / 0 (+ InventoryPagesLead); Lobby/Match 62 / 0;
Lobby/Gamemodes 48 / 0; Social/PartyClientR2 16 / 0; Social/PartyLayout 8 / 0; Lobby/LateScreens 13 / 0;
Lobby/Loadout 95 / 0; Lobby/SoonMinimal 9 / 0; Lobby/Missions 60 / 0; Lobby/PassScreen 22 / 0;
Missions/MissionsController 10 / 0.
Second batch (21:40–21:45Z): Equip/EquipControllerV4 10 / 0; Equip/EquipPrematch 5 / 0; Equip/EquipCore 17 / 0;
Admin/Dashboard 33 / 0; Titles/Controller 7 / 0; Titles/Overhead 9 / 0; Titles/Render 16 / 0; Shop/ShopFinal 34 / 0;
Shop/ShopGifts 10 / 0; Shop/ShopInk 36 / 1 → my #35 round 1 (a timer in ShopInk, which its spec forbids) → round 2 at
21:45Z → Shop/ShopInk 37 / 0 and Shop/ShopFinal 34 / 0 again.
Lobby/Lobby 191 / 3: the 2 known Lobby/LobbySpawnShine timing failures (not my scripts; UiFx.Shine), and
Lobby/LobbyDrips, which failed differently in two runs ("1.11 > 1.15" after task.wait(0.6); then "1.33 within 1e-4 of
1" after 2 s): it drives LobbyScreen + UiFx.Drips in real time, none of my changed scripts are on that path, and Studio
was heavily loaded (runs ~3x slower than in the morning). Flagged to audit-hud-ui (UiFx) and the lead for a rerun with
Studio in front. audit-hud-ui (21:5xZ): none of its changes touch Drips, LobbyScreen or ScreenCloner (its only UiFx
change is UiFx.Shine, meta#23); both readings fit fewer frames under load; the lead reruns it with Studio in front and
audit-hud-ui takes it as the kit owner if it still fails. Lock released 21:46:07Z.
rollback.lua: not dry-run in Studio (81 KB); checked locally (reverse hunks on every after/ copy give before/ byte for
byte) and every live checksum it starts from was confirmed in this window.

## Cross-owner / peer notes
- Peer files (sessions archived, so no peer messages; checksums recorded above): Shop v2 (GiftPicker, ShopPage, ShopLayout,
  ShopView), FinalInventory (InventoryController, InventoryScreenPages, InventoryModel, InventoryMotion), camera view
  (Showroom.Range: the lead OK'd the hunks, 12:44Z).
- audit-server: verified #5 #6 #11 server side; meta#2 (free-text filter) and meta#3 (craterig refused outside Studio) are
  its; D5's `CrateConfig.finalOdds` / `refundOf` / CrateRoll from the same rows / the Store catalog fields are its.
- audit-hud-ui: #34 (UiFx handles) checked with it; the LobbySpawnShine timing flake is in its UiFx.Shine area.
- audit-gameplay: #36's Loader / Bootstrap part.
- New server refusal reasons (audit-server, 21:34Z) with client text in audit-hud-ui's area (UIController.Menus Room
  screens): CustomLobbyCore Create "CreateCooldown", Kick "MatchInProgress", MatchVote "NotInMatch". CrateCore Open
  "Restricted" comes with its own message, which the inventory shows as is (Flow.notice falls back to it).

## Live checks not done (Edit mode only; no playtests here)
- A real failed avatar on the lobby plate (#2), a showroom step error in play (#3), a destroy mid-wipe (#4), a lost
  QueueStatus during a real teleport (#7), a dropped leave (#10): specs with fakes only.
- Gamepad A on the range (#20), a real Roblox purchase prompt over the Shop page with the wheel (#38), a wheel notch over
  Settings / the bundle card above the Inventory pages (meta#16), a slow server's late crate result (meta#4), two
  accounts for the gift picker (#16 #17), friends joining / leaving while the party screen is open (#22).
- D5's texts on PC / phone / console, and the CONTENTS toggle on the Pages look in play.

## Kept (the user's pick 12:30Z, relayed by the lead 15:1xZ; nothing was deleted here)
The user keeps the "check first" groups (Drafts and the old screen versions they belong to) as parked rollbacks, and the
Studio-only DevBridges as dev tools:
- client_ui_lobby#45: parked designs Hud, HudNew, HudCorner, WeaponsScreenV1 / V2, WeaponShopScreenV1 (fix before switching back).
- client_ui_meta#33: rollback code inside live modules (EquipController v1 paths, Pages stand-ins, old view models).
- client_ui_meta#41: old binders EquipViewV1–V3, InventoryScreenFinal, InventoryScreenV1, InventoryScreenMin.
- client_ui_meta#42: DevBridges + spec hooks in the 13 controllers listed above.

## Modular (2026-11-13, the plan's "Modular, fast, tested"; brief `../MODULAR.md`) — batch A LIVE 03:57Z, C 04:1xZ, B 04:34Z
Rule: anything repeated is written once and read; one owner per number; same behaviour (every read returns today's
value, pinned by spec Audit/Lobby/ModularReads, 1624524599). Hunks `tools/mod_*.py` → `after_mod/`; batches
`push/batch_MOD_A.lua` (11 pushes, independent) and `push/batch_MOD_B.lua` (3 pushes, ONLY after audit-server's CrateConfig
carries Icon + Rarity). Live checksums of every base were confirmed 2026-11-13 03:47Z (only CrateConfig had moved).

| item | outcome | script (before → after) |
|---|---|---|
| lobby#46 ability lock "10 s" | read `SpecialConfig.Lock` (UseSeconds, else Seconds) | WeaponsMinModel 2955632480 → 1589986178 |
| lobby#46 passive limit "2" | read `PassiveConfig.Slots` | (same hunk file) |
| lobby#46 ability key "X" | read `KeyBinds.ById.Special.Default` (+ DisplayName); "–" if unreadable | WeaponsFinalModel 3074411955 → 1272470093 |
| lobby#46 team sizes / chips / FFA "8 players" | read `QueueConfig.Playlists[<card's QueueId>]` TeamSize / MaxPlayers | GamemodesModel 576749217 → 3736288905 |
| lobby#46 PromptTimeout 60 | not changed: its owner `StoreConfig.PromptTimeout` is server-only by design (D4); the client keeps one value per Shop look (ShopMotion) + ShopController's fallback. Option for audit-server: send it in StoreCatalog | - |
| lobby#46 Ranked "level 100" | not changed: **decision** — the server's rule is `RankedConfig.AntiFarm.MinLevel` 5 and the Minimal card is always locked | - |
| lobby#46 map names | not changed: no client-side owner of map display names; **drift**: the FFA row says "Tidewater" while QuickFreeForAll's MapPool is TestingMap only (11-07); the FFA facts say "no parties" while FFA allows parties since 11-08 | - |
| lobby#46 level rule (5 kills, max 50) | not changed: no config owns it (WeaponsFinalModel is its one owner; the passive tiers come from PassiveConfig.Unlocks) | - |
| lobby#46 LoadoutModel.AbilityKey "Q / 4" | not changed: stale (the Special is X since 10-16) but a visible text on the older looks → listed | - |
| meta#35 EquipSender buckets | read `Remotes.<name>.RateLimit` (4/1, 5/2, 4/1) | EquipSender 3318735829 → 496534481 |
| meta#35 USE pacing (3, 1.05 s) | `UseBurst` / `UseGap` from `Remotes.RequestUseItem.RateLimit` | InventoryScreenPages 984092272 → 3343920793 |
| meta#35 seen-mark spacing 1.05 s | `MarkGap` from `Remotes.RequestMarkSeen.RateLimit` | InventoryController 625826131 → 1686231608 |
| meta#35 Flow sizes 32 / 64 | read `PassiveConfig.MaxSeenPerRequest`, `ItemCatalog.MaxIdLength` | Flow 1342432354 → 1867194633 |
| meta#35 AdminDashboardController 8 / 64 | no change: it already reads `Shared.Admin.AdminProtocol` (8 / 64 are its fallbacks if the module is missing) | - |
| meta#35 accessor | none needed: `Remotes` exports each RateLimit (told audit-gameplay) | - |
| lobby#37 buy entry Price / Owned | dropped from the three live call sites (nothing read them); `ShopModel.press` takes `BuyRef { ItemId, SkinId }` | ShopModel 2973656652 → 932129095; LobbyController 4011263004 → 3824092679; WeaponsScreenFinal 1846394097 → 1110887420; WeaponsScreenMin 1380817795 → 3984465776 |
| lobby#37 parked screens (V1, V2, WeaponShopScreenV1) | kept (old versions stay, the user's pick) | - |
| meta#34 crate pictures (3 copies) | read CrateConfig `Icon` (audit-server's, LIVE 04:25Z at 633672226) — batch B **LIVE 04:34Z** | InventoryModel 1765343080 → 3998252731; CrateOpenModel 2843791653 → 3949586368 |
| meta#34 crate card colour / rarity (2 copies) | `FinalCardColor` (crates from CrateConfig `Rarity`, consumables from ConsumableConfig `Rarity`, else finalColor's defaults) and `STACK_RARITY` the same (else Common / Rare) — batch B **LIVE 04:34Z** | (InventoryModel, above); InventoryScreenPages 3343920793 → 159784829 |
| meta#34 consumable "Rare / Blue" | read: audit-gameplay's ConsumableConfig carries `Rarity = "Rare"` per item (3407865081), read through `InventoryModel.consumables()` (its FALLBACK has no Rarity, so the defaults stay Blue / Rare) — batch B | (InventoryModel, InventoryScreenPages, above) |
| meta#34 InventoryModel.FALLBACK | kept: ConsumableConfig owns the data; the fallback is the "module missing" path its spec pins | - |
| meta#34 ShopView Fallback / FALLBACK_OFFERS / FALLBACK_PACKS | not changed: stale price copies used only if ShopCatalog fails → **proposal** for the lead: empty fallbacks (a missing catalog shows nothing rather than old prices) | - |
| meta#34 InventoryScreenPages ART_BOTTOM | kept: per-picture measured bottoms keyed by asset id (layout data of those PNGs) | - |
| meta#34 EquipViewV4 per-item pictures | kept: parked binder (old versions stay) | - |
| PendingRequest helper | waiting for audit-hud-ui (adopt for Inventory / Equip / Crate / Shop if it lands) | - |

Window 1 (03:55:41–03:59:25Z, studio 92e99a15-…): batch A's 11 pushes LIVE at the checksums above (all compiled);
ModularReads.spec created (1624524599). Runs: Audit/Lobby/ModularReads 9 / 0 (+1 skipped: CrateConfig part),
Lobby/WeaponsMinModel 21 / 0, Lobby/WeaponsFinalModel 37 / 0, Lobby/Gamemodes 48 / 0, Lobby/ShopModel 17 / 0,
Audit/Lobby/EquipSends 3 / 0, Inventory/InventoryController 46 / 0, Inventory/InventoryPages 52 / 0, Lobby/TestRange 22 / 0,
Lobby/WeaponsScreenMin 19 / 0, Lobby/WeaponsScreenFinal 54 / 1 → its BUY test pinned the dropped Price (a spec was the only
reader) → `tools/mod_spec_weaponsfinal_1.py` (Tests.Lobby.WeaponsScreenFinal.spec 3109674314 → 2422948396: Price is nil)
→ 55 / 0. rollback.lua rebuilt with batch A (`tools/rollback_order.txt`).
Plan for the rest: push batch A, install ModularReads, run Audit/Lobby/ModularReads, Lobby/WeaponsMinModel,
Lobby/WeaponsFinalModel, Lobby/Gamemodes, Lobby/ShopModel, Audit/Lobby/EquipSends, Inventory/InventoryController,
Inventory/InventoryPages; after audit-server's CrateConfig is live: batch B + Inventory/InventoryModel,
Inventory/InventoryModelFinal, Crates/CrateOpenModel, Inventory/InventoryPages, Audit/Lobby/ModularReads again.

### Modular, window 2 (04:09:06–04:13:00Z): batch C (the shared owners audit-gameplay added) + the overnight decisions
| script | change | before → after |
|---|---|---|
| MatchmakingController.Banner | `clock` delegates to `Shared.Utilities.Format.clock` (identical body) | 3616477660 → 519619349 |
| MatchmakingController.Banner.MatchingBar | the same | 2272300200 → 2533874687 |
| MatchmakingController.MatchmakingModel | `Model.clock` → `Format.clock` (API kept) | 1815290092 → 4083142430 |
| LobbyController.LobbyView | "ActiveMap" ×3 → `Keys.Instances.ActiveMap` | 2274345734 → 1491552757 |
| EquipController | "Combatants" → `Keys.Instances.CombatantsFolder` | 644555213 → 926390376 |
| GamemodesModel (overnight) | see "Overnight decisions" | 3736288905 → 2415938887 |
| ShopView (overnight) | see "Overnight decisions" | 1860536681 → 1710813657 |
| ShopController (overnight) | PromptTimeout comment naming StoreConfig as the owner | 3653818259 → 3570797958 |
| Tests.Lobby.GamemodesMinimal.spec | the Ranked level / lock texts pinned to RankedConfig (was 100) | 2880579065 → 394589777 |
| Tests.Shop.ShopControllerPage.spec | a catalog without offers / coin packs shows no rows (fallbacks emptied) | 2427965269 → 2211556421 |
| Tests.Audit.Lobby.ModularReads.spec | v2: consumables' colour through `finalColor` | 1624524599 → 1332875216 |
Runs: Audit/Lobby/LaunchCheck 5 / 0, Audit/Lobby/ModularReads 9 / 0 (+1 skipped), Lobby/Gamemodes 48 / 0, Shop/ShopController
40 / 0 (+ ShopControllerPage), Lobby/Match 62 / 0, Equip/EquipControllerV4 10 / 0, Lobby/LobbyCamera 15 / 0.
PendingRequest (MODULAR.md): not built by audit-hud-ui (its condition, 2+ screens with one pattern, isn't met); my screens'
pending states differ (Inventory open / use, Equip saves, Shop purchase) → skipped.
rollback.lua: 53 scripts (`tools/rollback_order.txt`). The new LaunchCheck module and the new Audit/Lobby specs are new
instances (delete them to roll back).

### Window 3 (04:19:44–04:22:44Z, studio 92e99a15-…): row 9 swap + checks
- Row 9: 12 Party Image properties → 79115521440368 ("swapped 12 of 12; old id left: 0"); see "Overnight decisions".
- Batch B NOT pushed: CrateConfig is live at 3158166577 with no `Icon` / `Rarity` on any crate (audit-server's change
  hasn't landed). Batch B's three bases are unchanged (InventoryModel 1765343080, CrateOpenModel 2843791653,
  InventoryScreenPages 3343920793), so `push/batch_MOD_B.lua` still applies as staged.
- Runs: Social/PartyClientR2 16 / 0, Social/PartyLayout 8 / 0, Audit/Lobby/LaunchCheck 5 / 0, Audit/Lobby/ModularReads
  9 / 0 (+1 skipped: the CrateConfig part, as expected).
- Live LaunchCheck: NOT READY, 128 errors (unchanged, none mine: 124 product ids of 0, "TEST BUNDLE" ×2, ranked storage
  off while RankedTeamDeathmatch / RankedTurfWar are queueable), **12 warnings** (was 13: the Party icon warning is gone;
  11 rollback folders + Drafts 77 screens / 20,209 instances remain).

### Window 4 (04:33:20–04:36:20Z, studio 92e99a15-…): Modular batch B LIVE
- Pre-check: CrateConfig live 633672226 (audit-server, 04:25Z); the three bases unchanged. A fresh read of CrateConfig's
  source (the Edit-mode `require` still held the pre-04:25Z table) gives each crate's `Icon` / `Rarity` exactly equal to
  the old copies (KoiCrate 84947905280829 Legendary, StreetPaint 103799298909626 Common, NeonArcade 103735045190258
  Uncommon, CosmicVault 78237156454492 Epic); the consumables are `Rare` (Blue). The switch changes nothing on screen.
- `push/batch_MOD_B.lua`: InventoryModel 1765343080 (66735) → 3998252731 (67389); CrateOpenModel 2843791653 (12288) →
  3949586368 (12407); InventoryScreenPages 3343920793 (210509) → 159784829 (211068). All compiled, `--!strict` kept.
- Runs (the lead's 04:3xZ rule: only my specs plus the one or two that pin the changed code; no groups):
  Audit/Lobby/ModularReads 11 / 0 / 0 (its CrateConfig part runs now, no skip), Inventory/InventoryModelFinal 17 / 0
  (FinalCardColor for every crate / consumable, CrateIcons), Inventory/InventoryPages 52 / 0 (the crate cards' Rarity).
- `after/` updated; `tools/rollback_order.txt` + mod_invmodel_2, mod_crateopenmodel_1, mod_invpages_3; `rollback.lua`
  rebuilt: 54 scripts (after → before byte for byte offline). `push/rollback_check.lua` (checksums only): **54 of 54 at
  their after-checksums** live at 04:35Z, so the rollback applies cleanly.

## Overnight decisions (2026-11-13; the user's blanket permission 03:47Z, picks relayed by the lead; `../DECISIONS_OVERNIGHT.md`)
| item | pick (built) | where |
|---|---|---|
| Ranked card level | from `RankedConfig.AntiFarm.MinLevel` (5; was a copied 100); the card stays locked while ranked can't be queued (storage off, or no queueable ranked playlist outside Studio: today), with the existing lock / "Ranked opens soon" texts | GamemodesModel (+ GamemodesMinimal.spec) |
| Gamemodes FFA texts | the FFA row's map is its playlist's (`QueueConfig.QuickFreeForAll.MapPool` → "Testing Map", was "Tidewater") through GamemodesModel's existing `mapName`; "no parties" only where a playlist's MaxPartySize is 1 (FFA allows parties) | GamemodesModel |
| ShopView fallback price tables | emptied: the page's fallback offers and coin / gem pack rows are gone; the old shop's fallback Featured / three packs keep their slots but no prices (its layout needs three) | ShopView (+ ShopControllerPage.spec) |
| PromptTimeout | left, with a comment naming the server's `StoreConfig.PromptTimeout` as the owner | ShopController |
| LoadoutModel "Q / 4" | left (older parked looks) | - |
| Row 9: Party Remove icon 106704634675254 | **swapped, LIVE 04:20Z** (window 3, studio 92e99a15-…): the lead re-uploaded the same art (`reference/party_ui/build/art/party_back.png`, 531 × 167, one invisible pixel apart so Roblox doesn't de-duplicate it) as **79115521440368**; `push/row9_swap.lua` set `Image` "rbxassetid://106704634675254" → "rbxassetid://79115521440368" on exactly 12 ImageButtons: `StarterGui.UI.PartyScreen.Board.PartyColumn` BackBtn, LeaveBtn, Members.Member1..4.Options.RemoveBtn (6) and the same six under `StarterGui.UI.Drafts.PartyScreen_Import` — "swapped 12 of 12; old id left: 0" (scan of StarterGui / ReplicatedStorage / StarterPlayer / Workspace, Image + HoverImage + PressedImage). No code or attribute used the old id. Re-import kept: `reference/party_ui/build/art/ASSETS.json` `party_back` and `build/code/template_party.lua` `back` now say 79115521440368. Rollback: the same script with OLD / NEW swapped. **Owed**: the final playtest confirms it loads on the client | PartyScreen + Drafts.PartyScreen_Import (properties, no scripts) |
| Row 9: 203785492 | **not in the place**: LaunchCheck's scan (all script sources, every asset property of ImageLabel / ImageButton / Decal / Texture / ParticleEmitter / Beam / Trail / MeshPart / SpecialMesh / Sound / Animation / Sky, every string attribute, all game services) finds no reference, so it is requested at runtime: most likely an avatar's appearance (a player's or a bot's friend look loading an asset of the wrong type). Needs one live console capture to name the instance; nothing to remove in the place | - |

## Rules + scale (2026-11-13, `../RULES_AND_SCALE.md`)
- `ServerStorage.DevTools.LaunchCheck` (new, Studio-only, read-only; 69714792, 12398 bytes): `Run(opts?) -> { Ok, Errors,
  Warnings }` and `Report()`. Errors: ProductId / GiftProductId / *PassId of 0 (and 0 in a *Product* id table) in
  ShopCatalog / BundleCatalog; a player-facing name (DisplayName, Name, PageName, Title) with the word "test"; ranked
  storage off while a ranked playlist is queueable outside Studio; SpecArena or an unused IsTestMap map in
  ServerStorage.Maps. Warnings: rollback folders, the Drafts size, the two known failing asset ids if referenced (code,
  asset properties, attributes; DevTools / Tests skipped). The DevTools attribute `LaunchCheck` says how to run it before
  a publish: `print(require(game.ServerStorage.DevTools.LaunchCheck).Report())`.
- Spec Audit/Lobby/LaunchCheck (1092751756): fakes only (every rule fires, a clean set passes, Studio-only refusal,
  Report); it never judges the live place, so today's real errors don't fail the normal suite. 5 / 0.
- The live report (04:12Z): **NOT READY, 128 errors, 13 warnings**: every ShopCatalog deal / pack / gift product id and the
  TestBundle's are 0 (the user's job: create the products), "TEST BUNDLE" twice (ShopCatalog.Featured.Title,
  BundleCatalog), ranked storage off while RankedTeamDeathmatch / RankedTurfWar are queueable; warnings: 11 rollback
  folders, Drafts 77 screens / 20,209 instances, the Party icon id referenced 12 times.

## Dead specs (2026-11-13, the plan's "Make it tested"; `../DEAD_SPECS.md`, the 41 lines under audit-lobby-ui)
How: the 40 specs (all but LobbyHudMissions) pulled read-only through the Studio log (`push/dead_pull.lua` →
`dead/pulled/`, bytes + checksums verified, studio a07c2427-…), each flagged name read in its spec, then checked against
the live place: the live screens' and Drafts' `Version` attributes, the Drafts list, the swap / rollback scripts under
`reference/`, and a string-literal scan of every non-spec script (1214) for the runtime names.

| outcome | specs | names |
|---|---|---|
| **dead, fixed** | 3 | Lobby.PassScreen :: PassScreen_V2; Lobby.GamemodesScreen :: GamemodesScreen_V2; Lobby.GamemodesMinimal :: GamemodesScreen_V2 |
| rollback path, kept | 7 | WeaponsScreenV2 :: WeaponsScreen_V2; EquipViewV5 :: EquipScreen_V5; InventoryScreenV2 :: InventoryScreen_V2; ShopPageLayout :: WeaponShopScreen_Page; MatchingBar :: MatchmakingScreen_V2; LobbyHudCorner :: LobbyScreen_Polished; LobbyHudPolished :: LobbyScreen_Polished, LobbyScreen_PolishedPlay |
| runtime-made, no change | 30 (+ the other names in the 10 above) | everything else on the list |
| left alone (the lead) | 1 | Lobby.LobbyHudMissions :: LobbyScreen_PolishedMissions (the user's Missions session's spec) |

- **Dead, fixed.** `Drafts.PassScreen_V2` / `Drafts.GamemodesScreen_V2` were the drafts' import names until the 10-19
  LobbyHUDNew swap made them `UI.PassScreen` / `UI.GamemodesScreen`; the LobbyHUDNew rollback leaves both screens live
  (`reference/lobby_hud_new/build/rollback.lua`), so nothing parks them under those names again. Only the dead fallback
  lookup went (plus its doc / skip text); what each spec binds today stays: GamemodesScreen the live screen (Version
  InkShotGamemodes), GamemodesMinimal the live GamemodesScreen, PassScreen `Drafts.PassScreen_QuestsPass` (the Missions
  swap's parking; its rollback brings it back live as Version QuestsPass, the spec's live branch). Not repointed to
  `Drafts.GamemodesScreen_PreMatchmaking`: that is the older pre-matchmaking design (Gun Game card, TDM Join strip),
  which these matchmaking-era checks would fail on.
- **Rollback paths, kept.** Each name is exactly where that screen's own rollback parks the live screen, so after a
  rollback the spec keeps running instead of skipping; today each finds its target through the live screen first:
  WeaponsScreen_V2 (`loadout_inkshot/build/lead/rollback.lua`; live Version LoadoutV2), EquipScreen_V5
  (`game_loadout/build/rollback.lua`; live GameLoadout), InventoryScreen_V2 (`inventory_v2/build/rollback.lua`; live
  InventoryV2), WeaponShopScreen_Page (`shop_v2/build/lead/rollback.lua`; live ShopPage), MatchmakingScreen_V2 and
  LobbyScreen_Polished (`lobby_hud_polished/build/lead/rollback.lua`; live MatchingBar / LobbyHUDNewPolished),
  LobbyScreen_PolishedPlay (`lobby_hud_polished/build/play/rollback_play.lua`; LobbyHudPolished binds
  Drafts.LobbyScreen_PolishedJelly and the live PLAY lobby today). Removing them would weaken the specs after a rollback.
- **Runtime-made.** Built by the code under test (the literal is in the builder, or the passing case could not run
  without it): LeaderBubble (HudPolished), DevBridge (MatchmakingService, Studio Play), Ramp / Ledge (PlateBuilder),
  LobbyMotion / GainFloat (Hud / HudNew / HudPolished), LobbyNotice (Common), Shard / StagePop / StagePicture
  (LoadoutStage), LobbyIcon (WeaponModels), StickZone / Jump (WalkTouch), QuestDone / QuestPulse (QuestPanel), Row_
  (HudCorner), FpsShadow (HudCorner `name .. "Shadow"`), SettingsUiScale / BarInkFx (MatchingBar), Stat1.. (in the
  WeaponsScreen template), ShineRest / ShineSel (CardShine), WFTabSplat (WeaponsScreenFinal), InkLand (the ink
  helpers), AdminPanel / BubbleScale (PanelView), QuestText / QuestReward (HudCallouts), QuestCover / QuestPop
  (QuestToast), TitleRow (TitleMount), Title2 (OverheadTitles, "Title" .. userId), Results (CrateOverlay line 619),
  Crate1 (CrateShow), EquipInk / EquipSplat (EquipViewV1-3), Card_ / Tile_ / Slot_ / Tier_ / Skin_ / CrateIcon /
  ItemIcon (the binders' rows), Old (InventoryFx), RowBar (ShopLayout), OpenedCard (UpdateListScreen), SendBtn
  (GiftPicker). The absence checks among them (Results, RowBar, SettingsUiScale, ...) test names the code really makes.

### Dead-specs window (06:19:06–06:20:53Z, studio a07c2427-…; Edit only, under the lead's .playtest_lock note)
- `push/batch_DS.lua` (hunks `tools/ds_passscreen_1.py`, `ds_gamemodes_1.py`, `ds_gmmin_2.py`; ALU helpers re-installed
  after the restart): Tests.Lobby.PassScreen.spec 1917801364 (21397) → 3339851049 (21444); Tests.Lobby.GamemodesScreen.spec
  2484470508 (28603) → 1600430867 (28603); Tests.Lobby.GamemodesMinimal.spec 394589777 (33632) → 1239695572 (33572),
  on top of its overnight round. All compiled, `--!strict` kept.
- Runs (only the edited specs): Lobby/PassScreen 22 / 0 / 0 skipped, Lobby/GamemodesScreen 25 / 0 / 0, Lobby/GamemodesMinimal
  23 / 0 / 0: the same counts as before (PassScreen 22, "Lobby/Gamemodes" 48 = 25 + 23), nothing skips, so each binds
  the same screen as before.
- `rollback.lua` rebuilt with the three rounds: 56 scripts (after → before byte for byte offline); `push/rollback_check.lua`:
  **56 of 56 at their after-checksums** live at 06:20Z.

## Skips re-read (2026-11-13, the lead after the final playtest: real code bugs among the skips, fixed + spec'd)
Every id with a skip or a skipped part in the two tables above (17 lobby + 13 meta = 30), each counted once by the reason
for what is still open:

| reason | n | ids |
|---|---|---|
| **real code bug, fixed now** (spec'd, no live check) | 2 | lobby#39 (the range's BUY said "BUYING..." for a press the lobby dropped), meta#37 (a BACK close survived a hide and closed the next show) |
| done earlier in Modular (the table's skip marks were stale) | 4 | lobby#37, lobby#46, meta#34, meta#35 |
| perf pass (per-frame work / write-on-change; behaviour is right) | 10 | lobby#29, #31, #32, #33, #38, #40; meta#13, #14, #21, #28 |
| peer file | 4 | lobby#30 + #44 (HudPolished / HudCorner: the user's Missions Panel session), lobby#36 (Loader / Bootstrap, Shared); meta#32 (the coin chip needs a balance in audit-server's answer) |
| device / layout / design | 4 | lobby#42 (ScreenInsets, touch sizes: templates); meta#24 (emote wheel touch), #36 (equip Back on touch, phone by height), #39 (code-built UI vs the house rule) |
| latent error path (only with a broken template or an outside removal; a constructor refactor) | 2 | lobby#28 (Atmospheres parked in the hall), lobby#43 (a half-built Final binder before the fallback) |
| decision (the user's pick) | 1 | meta#9 (Reduce Motion stays ignored) |
| needs a live check | 1 | lobby#26 (boot order under a slow boot) |
| feature | 1 | meta#31 (CrateShow SetLod) |
| not needed | 1 | lobby#23 (a ShopController Unbind: the dead binder is already unwritable; ShopFinal is parked) |

Note-only parts left inside counted ids: lobby#39 raw reason codes and the exact-equality "saved" check (speculative:
needs the server's loadout normalization read; not reproduced), lobby#44 region label / GetTextSize / Enum.Font / the
GetFriendsOnline fallback, meta#32 "Nothing was spent" on an unknown refusal (display text; the server refuses before
spending), meta#37 glyphs / `Tiers = 19` / "Done!" / the banner wording / cosmetic jobs after a hide.

- **lobby#39 (range).** `Showroom.Range` (`tools/sk_range_4.py`, 1998141081 → 1826865586): after the one-press BUY, a
  purchase back at Idle (LobbyController's buy dropped it: its 1 s PURCHASE_SPACING, or a failed send) plays UiError and
  says the lobby's own spacing line "Please wait a moment"; a sent one (Pending) still says BUYING...; a hook without a
  Phase keeps BUYING... (LobbyController's TryOutHooks always carry it). Spec: Lobby/TestRange records the range HUD's
  Notice / Deny lines (a wrapper around the real Range.Hud through the fresh loader's cache, like its scene / input
  stubs) + one case (dropped → no BUYING..., the Deny line; sent → BUYING...), `tools/sk_spec_testrange_1.py`
  136385188 → 38401159.
- **meta#37 (Missions).** `PassController.Missions` (`tools/sk_missions_2.py`, 2104072318 → 2857012143): Shown counts
  shows (`_shows`); BACK's close (Missions.CloseDelay 0.05 s later) runs only in the show that scheduled it. Step doesn't
  run hidden, so before, a hide inside those 0.05 s kept the job and the next show closed at its first step. The other
  scheduled moments stay as they are (ink / sounds, or data: pill / tag text and the relink flag, which a blanket clear
  on Hidden would break). Spec: Audit/Lobby/MissionsBackJob (new, 1558417643).
- Window 06:46:06–06:48:40Z (studio a07c2427-…, Edit only). Spec first: Audit/Lobby/MissionsBackJob 1 / **1** ("closing"
  where "open" was expected) and Lobby/TestRange 22 / **1** (BUYING... recorded for the dropped buy) before the fixes;
  after them Audit/Lobby/MissionsBackJob 2 / 0, Lobby/TestRange 23 / 0, Lobby/MissionsScreen 27 / 0 (pins the binder).
  `rollback.lua` 57 scripts; `push/rollback_check.lua` **57 of 57** at their after-checksums at 06:48Z.
- Party plates (the lead's open item): both ids are Image assets (AssetTypeId 1), creator User 68666864, exactly like a
  Party image that loads (77837793220939, PartyColumn.Header.Panel): not a decal id and not an ownership mismatch, so the
  Creator Dashboard (moderation / processing state) is the place to look, as the lead listed.

## Round 4 (2026-11-13 afternoon; `../ROUND4.md`, the "audit-lobby-ui" list)

### 1. Party: `IsFriendsWithAsync` + the `TargetLoading` line (LIVE 12:47Z, window A)
- `PartyController` (round `tools/partyctl_r4w.py`, 1100401365 (30612) → 2612422567 (31050)): the friends check asks
  `IsFriendsWithAsync`; the deprecated `IsFriendsWith` only if the Async call fails (the file's own
  GetFriendsOnlineAsync pattern). Same round: the step's PerfProbe label.
- `PartyController.PartyModel` (`tools/partymodel_r4_1.py`, 4134162449 (10646) → 2076338749 (10824)):
  `Refusals.TargetLoading = "%s is still loading in: invite again in a moment"` (was the fallback "Couldn't invite %s"),
  shown through the party toast's existing News path (no new UI). Decision row R4-2 / R4-3.
- Spec Audit/Lobby/PartyLines (new, 3834083168): the line with the name, the fallback for unknown codes, Async first.
  Runs: Audit/Lobby/PartyLines 2 / 0, Social/PartyClientR2 16 / 0, Social/PartyModel 13 / 0.

### 3. TEST BUNDLE → KOI SKIN BUNDLE (audit-server's item 4): fits (checked in the measurement playtest, 12:54Z)
Measured on the live screens (viewport 1464 × 640): the showroom bundle card's Title (TextScaled, box 207 × 31) needs
216 px for "KOI SKIN BUNDLE" → shrinks to 0.96 ("TEST BUNDLE" 180 px fits); the Weapons screen's toast "Comes with the
KOI SKIN BUNDLE (Shop)" needs 378 of 652 px → fits; the gift toast "@<20-char buyer> sent you KOI SKIN BUNDLE!" scales
0.51 (today 0.54: the buyer's name drives it); the live Weapons cards have no LockName line. So no "KOI BUNDLE"
fallback (decision row R4-5). Sent to audit-server 12:55Z with the two Lobby specs that pin the catalog name:
`Tests.Lobby["WeaponsModel.spec"]` line 661 ("GET IT IN THE TEST BUNDLE", live 3415055618) and
`Tests.Lobby["WeaponsFinalModel.spec"]` lines 411 / 418 ("TEST BUNDLE", live 2164916106); the Shop specs use their
own fakes (unaffected). audit-server (≈13:0xZ): "KOI SKIN BUNDLE" it is; it edits both specs in the same window as the
BundleCatalog line, checksum-gated on those two values, and sends the new checksums (neither spec is in my rollback).
LIVE 13:30Z (audit-server): BundleCatalog 238763190 → 4125122377; Tests.Lobby["WeaponsModel.spec"] 3415055618 →
2065361253 ("GET IT IN THE KOI SKIN BUNDLE"); Tests.Lobby["WeaponsFinalModel.spec"] 2164916106 → 4261987687 (the test
name and SourceText "KOI SKIN BUNDLE"). Its runs: Lobby/WeaponsModel 50 / 0, Lobby/WeaponsFinalModel 37 / 0,
Shop/ShopController 40 / 0, Shop/ShopFinal 34 / 0, Lobby/LoadoutModel 61 / 0, Audit/Lobby/LaunchCheck 5 / 0 (the two
"TEST BUNDLE" errors gone). Later edits of those two specs build on the new checksums.

### 2. Perf pass (lobby #29 #31 #32 #33 #38 #40; meta #13 #14 #21 #28)
How it was measured: PerfProbe labels on the 15 lobby steps (round `tools/*_r4w.py`, window A, LIVE 12:47Z: off unless
a capture runs), then a short lobby playtest under both locks (12:48:28–12:54:19Z): DiagnosticsController DevBridge
Begin / Finish, 20 s idle, then each screen opened through LobbyController's flow (DevBridge Open <route>) for 10 s.
Studio was in the background, so render-step labels ran ~15 / s: for those the per-call number is the per-frame cost.
Numbers: `r4/perf_before_idle.txt` (before) and `r4/perf_after.txt` (after).

Drafted in parallel (8 offline helpers on disjoint files, brief `r4/BRIEF.md`, dry runs `tools/hunkcheck.py`; every
hunk reviewed here, applied with `tools/hunks.py`; 30 hunk files `tools/pf_*.py`, batches `push/batch_R4_1..6.lua`):

| finding | what changed (look and behaviour identical) | scripts (hunk file) |
|---|---|---|
| meta#13 Pass (the biggest always-on cost) | PassController stepped the coming-soon Minimal frame's MinimalKit motion every frame (a few hundred writes) also while not on screen: it now rests after 2 s with nothing moving and wakes on bind / hide / press / any pointer, selection or activation signal of its buttons; the shared MinimalBlur stays exactly as its step would leave it | PassController (pf_passctl) |
| meta#14 Missions | the ink layer is caught up once instead of stepped every frame while nothing is live; the timer text only when the whole second changes; counters / "n/target" formatted only on change | Missions (pf_missions) |
| meta#13 Quest / Equip | the per-frame step closures made once (same pcalls) | QuestController (pf_questctl), EquipController (pf_equipctl) |
| meta#13 / #28 admin | `powersOn()` kept until a player attribute changes (was ~15 GetAttribute per frame); the badge / row parts found once (re-found when they leave); the close button's and toasts' labels collected once and again after a descendant comes or goes (were GetDescendants every frame) | AdminDashboardController (pf_adminctl), HudEntry (pf_hudentry), DashView (pf_dashview) |
| meta#13 Shop / Inventory / UpdateList (hidden) | not changed: Shop's once-a-second rebuild keeps the hotbar badge and purchase targets current and its binder writes are signature-guarded (skipping while hidden would let the binder animate a deal change at the next open); Inventory 0.006 and UpdateList 0.002 ms per frame hidden | - |
| meta#14 Equip | the loadout screen writes a slot / card / glow / countdown part only when a value it is made of changed (per-part last-input tables, cleared by every Open, drawSlot and placeCards); the caption's labels kept | EquipViewV5 (pf_equipv5) |
| meta#14 Inventory | a card's writes are skipped when every input of them is unchanged and no force pass runs; wells / pager / buttons / pop-up positions the same way; one shine step per card (the pcall only while a band can change). Caveat: a UIScale added to Templates.Card.Count.Splat would need this guard revisited | InventoryScreenPages (pf_invpages) |
| meta#21 titles | the layout cache capped (512) and a measure already running for the same name shared; one gradient per flush (the same maths, reused by a layer's letters); a resting per-letter layer whose inputs equal its last pass is skipped (gated by a look-identity snapshot, see the window); switches `TitleRender.LiteSimple` / `RowWordLabels` OFF = today's look (decision rows) | TitleText (pf_titletext), TitleRender (pf_titlerender) |
| lobby#29 | LobbyController's settings-menu check made once (a field: the chunk is near Luau's 200 locals); the rest of its step carries timers and sends and stays | LobbyController (pf_lobbyctl) |
| lobby#31 | Gamemodes (the live binder is GamemodesMinimal): the 7 reveal groups re-apply only when their alpha changes, parts found once, writes on change; Party cards skip the tag when its inputs are unchanged, the thumb on change; the invite toast's anchor reads trimmed; matchmaking's gear button and party-line parts kept, writes on change; `table.pack` gone from the controllers' `call()` | GamemodesMinimal (pf_gmminimal), GamemodesController (pf_gamemodes), PartyScreen (pf_partyscreen), PartyToast (pf_partytoast), MatchmakingController (pf_mmctl), MatchingBar (pf_matchingbar) |
| lobby#32 | Test Range: module look-ups kept per build, one RaycastParams per build / hall, the frame body made once; its HUD keeps found parts and writes FAVORITE / the 24 charge dots on change, skips the counter texts under the hidden board; dummies placed only when they move; the grey room's two closures made once | Showroom.Range (pf_range), Range.Hud (pf_rangehud), Range.Dummies (pf_rangedummies), Showroom (pf_showroom) |
| lobby#33 | Weapons: no key tables / closures per card, stat and kills / coins strings formatted on change, the stage step closure made once (the 0.5 s forced repaint stays: UiScreens' fade restore relies on it); WeaponsMotion: no per-entry closures, ink splats' Size / Rotation / Visible on change; LoadoutStage: tables refilled, writes on change, the tint clone's colours only when the flash changes; LobbyWalk: no per-walker closure, the camera's start distance only where it is used (the per-walker raycast stays: streaming can change its answer) | WeaponsScreenFinal (pf_weaponsfinal), WeaponsMotion (pf_weaponsmotion), LoadoutStage (pf_loadoutstage), LobbyWalk (pf_lobbywalk), WeaponsScreenMin (pf_weaponsmin) |
| lobby#38 | Shop page: the waiting GEM / COIN PACKS cards' entrance curves memoized (pure), the page's own card parts written on change, 17 prices' no-op look calls skipped, the gift rows' transparencies on change; ShopLayout's InView walk trimmed; ShopInk droplets' Visible / Rotation on change | ShopPage (pf_shoppage), ShopLayout (pf_shoplayout), ShopInk (pf_shopink) |
| lobby#40 | closed: the box measure and the three input connections belong to LobbyView's pedestal view, which the live lobby (the plate: LobbyWalk) never binds (no LobbyView label in the capture); the deploy flag part was fixed 11-12 | - |

Window C (13:50:52Z →, studio e52500d5 since the 13:07Z restart): pre-check 32 / 32 bases at their expected checksums
(window A's pushes survived the restart; SoonMinimal 3898701489 and MinimalKit 3124902407 = the autosave the Pass proof
read). Titles gate: `push/r4_titlesnap.lua` (FreshRequire, Inferno / Glitch / TidalWave × 2 names × Full / Lite, t = 0..6 s,
every 10th frame: every label / stroke / gradient property hashed) twice on the live code = identical (deterministic),
then `push/r4_titlesnap_clone.lua` on a detached clone of UI.Titles with the two hunk files applied = **identical to the
live code's** (12 renders × 19 frames): the TitleText / TitleRender changes draw exactly what today's code draws.
Test Range before-capture (both locks 13:54:48–13:57:32Z): Weapons → TEST (RoomOpen true), Showroom.Range 1.736 ms per
rendered frame. Then my session was cut off (~13:59Z, back 14:56Z): the Studio lock stayed held until 14:56:34Z (told the
lead); at 14:57Z no Studio was connected to the MCP (a RobloxStudio process ran). The 30 perf scripts are staged, not
pushed; rollback.lua (69 scripts) is rebuilt and checked offline.

Window D (RESUMED by the lead 21:0xZ; studio d15df2d4, the place reachable again): pre-check 32 / 32 at base (21:10Z,
nothing changed while Studio was offline); `tools/alu_helpers.lua` reinstalled; the 6 batches staged in Studio memory
BEFORE the lock (`_G.R4S[1..6]`, long strings, each checked against its local file: 3425738760 / 3894286135 / 3756764411 /
299077251 / 2058345106 / 2838554234; no place change), so the hold only ran them. Lock 21:24:44-21:36:22Z (Edit only):
- 29 of 30 LIVE at their after-checksums (the base table above; each push: base gate, unique hunks, after gate, compile,
  `--!strict`, UpdateSourceAsync, live re-read).
- **WeaponsScreenFinal refused by the compile gate**, nothing written: "Out of local registers when trying to allocate
  followFocus: exceeded limit 200" (pf_weaponsfinal's nine new locals sit in the bind function, already near Luau's 200
  registers; the offline dry run cannot see that). Reworked as `tools/pf_weaponsfinal2.py` (built by
  `tools/mk_pf_weaponsfinal2.py`): the same nine changes, its new state (the kills / coins memo, the tab bases, the stage
  step) in ONE local table `held` = one register. Base 1110887420 (151253) -> 3738170033 (154521), batch
  `push/batch_R4_3b.lua` (735474948), LIVE ~21:32Z. after/ updated (the refused version kept as
  `dead/...WeaponsScreenFinal.after_pf1_refused.lua`); `tools/rollback_order.txt` now names pf_weaponsfinal2;
  rollback.lua rebuilt (69 scripts, 302197 bytes; old one in `dead/rollback_69_before_wsf2.lua`), push/rollback_check.lua
  regenerated (69 rows).
- Specs, 40 filters, **975 tests, 0 failed**: Equip/EquipViewV5 40, Equip/EquipPrematch 5, Equip/EquipControllerV4 10,
  Quests/QuestPanel 9, Quests/QuestToast 11, Admin/DashboardView 10, Admin/DashboardModel 16, Lobby/PassScreen 22,
  Lobby/SoonMinimal 9, Lobby/Missions 62, Audit/Lobby/MissionsBackJob 2, Lobby/Gamemodes 48, Lobby/MatchingBar 30,
  Lobby/Match 62, Social/PartyClientR2 16, Social/PartyLayout 8, Social/PartyModel 13, Audit/Lobby/PartyCards 4,
  Audit/Lobby/PartyLines 2, Lobby/LoadoutStage 21, Lobby/LobbyPlate 23, Lobby/LobbyCamera 15, Audit/Lobby/WalkerRetry 5,
  Titles/Overhead 9, Inventory/InventoryPages 52, Inventory/InventoryController 46, Shop/ShopPage 45, Shop/ShopLayout 20,
  Shop/ShopInk 37, Shop/ShopController 40, Audit/Lobby/ShopWheel 4, Lobby/TestRange 23, Audit/Lobby/RangeGuards 6,
  Lobby/FiringRangeHud 9, Lobby/Showroom 63, Titles/Render 16, Titles/Looks 19, Titles/RenderPainter 6; then, on the
  new WeaponsScreenFinal, Lobby/WeaponsScreen 100 and Lobby/WeaponsFinalModel 37.
- Lesson: `_G.ALU.runMany` started straight from execute_luau runs its first spec before the call returns (task.spawn
  resumes at once), so the MCP call times out while Studio keeps working; start it with `task.defer`. A timed-out push
  call can still have run: re-read the live checksum before deciding anything (the WSF one had landed).
- At 21:36:27Z the peer build "Gamemode Selector plan with animations" took .studio_lock (new GamemodesMotion /
  GamemodesLayout modules + a LobbyFlow hunk; CONTRACT 21:1xZ: it hunks this session's Gamemodes files only after the
  perf batches and Remove Ranked are live). The after capture waits for both locks.

After capture (both locks 21:41:29-22:00:25Z: 19 min, 4 over the 15-minute cap, told the lead; Play 21:42-21:59Z):
`r4/perf_after.txt`. Rollback check after it: **69 / 69 at after** (push/rollback_check.lua). testingmap told "your
window" 22:00Z.

| capture | label (the screen's own step) | before (12:49Z / 13:56Z) | after (21:43-21:50Z) | ShopController (code unchanged) before -> after | fps before -> after |
|---|---|---|---|---|---|
| lobby idle | PassController (ms/frame) | 0.158 | **0.065** | 0.014 -> 0.695 | 58.9 -> 13.4 |
| lobby idle | AdminDashboardController (ms/frame) | 0.046 | 0.841 | | |
| lobby idle | TitleController (ms/call) | 0.232 | 0.969 | | |
| lobby idle | LobbyController (ms/call) | 0.034 | 0.225 | | |
| lobby idle | EquipController (ms/frame) | 0.027 | 0.091 | | |
| Weapons | LobbyController (ms/call) | 0.892 | 2.504 | 0.044 -> 0.215 | 52.9 -> 29.5 |
| Shop | LobbyController (ms/call) | 1.092 | 16.653 | 0.036 -> 2.191 | 56.5 -> 6.1 |
| Inventory | InventoryController (ms/call) | 0.955 | 3.706 | 0.018 -> 0.452 | 57.5 -> 10.2 |
| Pass | PassController (ms/frame) | 0.456 | 0.439 | 0.068 -> 0.540 | 55.8 -> 23.6 |
| Party | PartyController (ms/call) | 0.184 | 0.455 | 0.017 -> 0.665 | 58.4 -> 7.8 |
| Gamemodes | GamemodesController (ms/call) | 0.795 | 1.514 | 0.020 -> 1.008 | 58.4 -> 8.8 |
| Update List | UpdateListController (ms/call; not changed) | 0.288 | 0.426 | 0.026 -> 0.447 | 56.9 -> 24.0 |
| Test Range | Showroom.Range (ms/call) | 1.736 | 2.445 | 0.155 -> 1.507 | 24.6 -> 13.3 |

**These two columns cannot be compared one to one.** The after capture ran in a degraded Studio: about 9 GB in use, a
4.1 GB Lua heap, the machine swapping (CONTRACT: swap 10.4 / 11.3 GB), 13 fps idle against 59. Code this pass did not
touch slowed 10-60× (ShopController; UpdateListController's own step 1.5×), and the means are carried by GC / swap
pauses (frame max 1.4-2.1 s in Shop, Party and Gamemodes). The one clean signal is PassController: 0.158 -> 0.065 ms a
frame at idle even in this slow run, the coming-soon frame no longer stepping off screen (meta#13, the biggest
always-on cost before). Owed: one re-capture in a FRESH Studio (right after a restart, nothing else running) with the
same two scripts (TAG "after2"), to put fair numbers next to the before column. **The lead takes that re-capture in
its final pass** (22:1xZ, after restarting Studio for memory: new studio id 46e3ce5c-53af-4819-9b73-a81f2cce391e;
`_G.ALU` must be reinstalled there). Behaviour and look are covered by the
975 green tests and the Titles look-identity gate.

### PAUSED (the user, 15:0xZ: "pause what you're doing until studio is opened again")
No locks held, nothing running. Resume only on the lead's "resume" message (not when Studio comes back by itself):
1. Pre-check (`push/r4_precheck.lua`, new studio id), reinstall `tools/alu_helpers.lua`.
2. One window: `push/batch_R4_1..6.lua` (30 perf scripts; batch 6 = Titles, gate already passed), the covering specs,
   the after capture (`push/r4_measure_after.lua` + `push/r4_measure_range.lua` with TAG "after"), `push/rollback_check.lua`
   (69 scripts), then CHANGES.md + "round 4 done" to the lead.
3. Remove Ranked (the lead, ~15:00Z, ROUND4.md "Added 13:5xZ"): drafting not started beyond the reading. Plan:
   GamemodesModel drops the Ranked section / RankedCard when `RankedConfig.Enabled == false` (nil = today);
   GamemodesMinimal hides a saved frame's leftovers (Sec_Ranked, Row_RankedCard, Tab_3); the InkShot binder
   (GamemodesController.GamemodesScreen, pull it) hides its RankedCard; the two Gamemodes specs' Ranked cases follow the
   switch; LaunchCheck: the storage rule passes while Enabled = false and a new error fires if a ranked playlist is still
   queueable. audit-server's answer (tentative while paused; it confirms on resume): the static flag. QueueConfig's
   ranked playlist builder sets `Queueable = RankedConfig.Enabled ~= false` at require time, so with Enabled = false
   RankedTurfWar, RankedTeamDeathmatch and DevRanked read `Queueable == false`, and QueueRules, the lists and
   OpenMatches refuse or skip them through that one flag. LaunchCheck rule: with `RankedConfig.Enabled == false`, any
   `QueueConfig.Playlists` entry with `Ranked == true and Queueable ~= false` is an error. If the server paths turn out
   not to honour Queueable, audit-server names the shared function before anything lands.
Cause (the lead, 15:0xZ): since 13:59Z a Fortinet firewall on the user's network intercepts TLS for www.roblox.com /
create.roblox.com (certificates from "FG-5KET021900018"); Studio rejects them, Team Create disconnected at 13:59:22Z and
the MCP lost the place. No Studio restart, no workaround; the 6 batches stay staged and this session's window is first
once the lead says Studio is back.
Pause confirmed (the lead, 15:0xZ, passing on the user's "pause with what your doing, wait till later"): push nothing,
no playtests, no locks, no lock grabber or Studio poller. Checked 15:04:03Z: no `.studio_lock`, no `.playtest_lock`, no
grabber or poller process, no queued notifications. The 30 perf scripts (`push/batch_R4_1..6.lua`) and the Remove Ranked
work stay staged; this session's window is first when the lead sends "resume".

### 4. Remove Ranked (the lead ~15:00Z, ROUND4.md "Added 13:5xZ"): LIVE 23:08Z (decision rows R4-47..R4-49)
Not pushed: it lands in a window after audit-server says `RankedConfig.Enabled` is live (audit-server's tentative
answer: QueueConfig sets `Queueable = RankedConfig.Enabled ~= false` on every ranked playlist at require time).
Staged apart from after/ in `after_rr/` (`tools/hunks.py --src=... --dst=after_rr`), batch `push/batch_RR.lua`
(4218004661, 20139 B, 9 pushes; bases copied to before/ for the three scripts new to the rollback):

| script | round (hunk file) | before -> after |
|---|---|---|
| GamemodesController.GamemodesModel | `rr_gmmodel_1`: `GamemodesModel.rankedShown()` (= `RankedConfig.Enabled ~= false`); `Minimal.Sections` / `Minimal.Modes` drop "Ranked" / "RankedCard" while it is false (Ranked is the last section: the others keep their numbers) | 2415938887 (28059) -> 3595922709 (29117) |
| GamemodesController.GamemodesMinimal (the live binder) | `rr_gmmin_1`: `GamemodesMinimal.hideUnlisted(r)` at bind hides a saved frame's Sec_ / Row_ / Tab_ parts M no longer lists; `Press("Tab_n")` only for listed tabs | 3297024529 (48638) -> 2776431802 (49917) |
| GamemodesController.GamemodesScreen (the InkShot binder, today a rollback design) | `rr_inkshot_1`: the Ranked card hidden and unbound while ranked is off; Destroy shows it again | 285405956 (23643) -> 54758107 (24241) |
| DevTools.LaunchCheck | `rr_launchcheck_1`: `RankedConfig.Enabled == false` -> the storage rule passes, and any playlist with `Ranked == true and Queueable ~= false` (Studio-only too) is an error "RankedConfig.Enabled is false but ranked playlist X is still queueable" | 69714792 (12398) -> 1208143584 (13306) |
| Tests.Audit.Lobby.LaunchCheck.spec | `rr_spec_launchcheck_1`: the case "ranked removed (Enabled = false)" (closed -> Ok; open Ranked4v4 / DevRanked -> the new errors, no storage error) | 1092751756 (6485) -> 351289791 (7655) |
| Tests.Lobby.GamemodesMinimal.spec | `rr_spec_gmmin_1`: RANKED from the live switch (ORDER / QUEUES / the last tab follow it; the Ranked cases conditional) + a case pinning hideUnlisted on a saved frame whatever the switch says; then the Gamemode Selector build's finder round `rr_spec_gmmin_swap_1` (their SWAP_IMPACT.md B1 + B2, no-ops before their swap; reproduces their proposed copy exactly) | 1239695572 (33572) -> 2903793995 (37113) -> 1398326783 (37803) |
| Tests.Lobby.GamemodesScreen.spec | `rr_spec_gmscreen_1`: RANKED from `GamemodesModel.rankedShown`; "Soon!" for Ranked only while it is on, else hidden + unbound; the stop case hovers a bound card; then `rr_spec_gmscreen_swap_1` (their Hunk A) | 1600430867 (28603) -> 2962624886 (29255) -> 1960341172 (29763) |

Look: only the removal. The live Minimal screen: Ranked is the last group, so on PC the list just ends after 4v4 (nothing
moves up or apart), on phones the tab bar has ARCADE / DUELS. The InkShot design (rollback only): the Ranked card's slot in
the Competitive row stays empty (its place to be confirmed in the window). **The lead, 22:1xZ: no objection, land it as
drafted once audit-server says the switch is live; carrying the selector's two finder-only spec hunks is fine; send that
session the after-checksums of both specs with the Gamemodes ones.** None of these 7 scripts is among the four the
Gamemode Selector hunked (LobbyController, GamemodesController, MatchmakingController, LobbyFlow): nothing to rebase. Still to do IN the window (read-only): the
search of the lobby's other scripts for a way into ranked (the pulled LobbyScreen binder, matchmaking, LobbyFlow and
Party have none), MinimalKit.fxTabs with two tabs, the live gui Version. Specs after the push: Lobby/GamemodesMinimal,
Lobby/GamemodesScreen, Lobby/Gamemodes, Audit/Lobby/LaunchCheck, plus a live `LaunchCheck.Run()` (no ranked error).
**LIVE 23:08Z** (studio 46e3ce5c, lock 23:07:34-23:09:13Z, Edit only; audit-server's switch live 22:38Z): pre-check 7 / 7
bases + `RankedConfig.Enabled = false` read live; the batch staged in Studio memory first (`_G.R4S.RR`, 4218004661 =
the file); all 9 pushes at the after-checksums in the table. after/ now holds them (after_rr/ folded in), the 9 rounds are
in `tools/rollback_order.txt`; rollback.lua rebuilt: **72 scripts, 321612 bytes** (checked offline after -> before byte
for byte; old one in `dead/rollback_69_before_rr.lua`), push/rollback_dry.lua + push/rollback_check.lua regenerated.
- Specs: Lobby/Gamemodes **49 / 0** (48 + the new hideUnlisted case), Lobby/GamemodeSelector **187 / 0** (the peer build's,
  run on its request), Audit/Lobby/LaunchCheck **6 / 0** (5 + the Enabled = false case).
- Live LaunchCheck (fresh require, SkipAssetScan): **OK, 0 errors, 12 warnings** (11 rollback folders + the Drafts size);
  Enabled=false, `rankedShown()` false, the model builds Arcade + Duels (7 modes); RankedTeamDeathmatch / RankedTurfWar /
  DevRanked all `Queueable=false`.
- Read-only checks in the window: the live gui is UI.GamemodesScreen Version "InkShotGamemodes" with its Minimal frame (=
  the Minimal binder is what players see); outside Drafts the only parts named or saying "ranked" are that screen's own
  (now hidden at bind); MinimalKit.fxTabs keys tabs by TabIndex and ignores an index nobody sets (no hunk needed); the
  InkShot board's RankedCard is the right-hand column of the Competitive row (pos 0.864, full height): that column stays
  empty in the parked design. Client scripts that still say "ranked": RankedController / RankedPanel (audit-gameplay),
  UIController.Menus (Play, Room, the Ranked / Playlist models) and MatchHud lines (audit-hud-ui), MatchmakingModel's
  refusal lines (shown only for a refused ranked search, which the lobby can no longer start), comments: no other lobby
  way into ranked.
- Live rollback check after it: **69 of 72 at after**; the other 3 are the Gamemode Selector build's hunked scripts
  (GamemodesController 3192859517, LobbyController 1998940116, MatchmakingController 3272771336): that build's rollback
  runs first (CONTRACT.md), then this one is whole again.
Peer note: the Gamemode Selector build's three hunks are live since 22:04Z (LobbyController 1998940116, GamemodesController
3192859517, MatchmakingController 3272771336): this session's rollback.lua refuses until that build's own rollback has put
those three back (latest first).
After it lands (the lead, 22:2xZ): message the Gamemode Selector session (local_3e389a87) directly with the live after
checksums of GamemodesController, GamemodesMinimal, GamemodesModel, the InkShot binder, MatchmakingController, MatchingBar,
LobbyFlow and the two Gamemodes specs (read live at that moment: three of them now carry that build's own hunks); its swap
hunks follow on top, and it sends before / after checksums back.

## Round 6 (2026-11-14 night; `../ROUND6.md`, the "audit-lobby-ui" list)

Studio f5befaa2-27c0-4fe1-844c-a13b7132aa41. Start check 01:1xZ: `push/rollback_check.lua` 69 / 72 at their
after-checksums; the other 3 (GamemodesController 3192859517, LobbyController 1998940116, MatchmakingController
3272771336) are the Gamemode Selector's hunks on top, as recorded.

### 1. The leave fix's Equip half (only if audit-hud-ui asks)
Not asked (as of 01:50Z). Checked anyway: with the live V5 loadout (EquipViewV5) the Equip frame binds digits, Q / E,
LB / RB, pad X, Backspace and pad B only; it does not bind or sink L or pad Y (S / pad Y are bound only by the old
non-LoadoutSelect designs). So the frame itself does not swallow L / Y; the block the lead found is MatchHud's gate
while the Equip screen is up (audit-hud-ui's files). Ready to add an Equip hunk if their fix needs one.

### 2. client_ui_meta #31: the crate show at the low-detail tier (switch, default OFF)
- **What was wrong.** CrateLod picks Full / Lite for every show ~4x/s, but CrateShow's handle had no `SetLod`, so a
  running show kept the LOD it started with: a show that drifted out of the Full radius (or lost its Full slot) stayed
  Full, and the "3 Full at most" budget could be exceeded. Each visible reveal card also wrote Enabled, its height and
  its stroke every frame.
- **Switch.** `CrateController.LiveLod = false` (today). On: shows are played with `opts.LiveLod`, so the handle has
  `SetLod`, and the existing evaluateLod branch reaches a running show. Off: a real show has no `SetLod` (exactly as
  before); a stand-in show module with its own `SetLod` is still called, as before (the Crates/CrateController spec).
- **CrateShow** (`tools/r6_crateshow_1.py`, 4115001522 → 3604772611): what a Full build adds that a Lite build leaves
  out is marked heavy while it is built (the Default loop's Full-only block; a style's whole Full build). `SetLod("Lite")`
  on a Full show steps every heavy effect once at t = -1 (each hides itself there), then skips them; heavy one-shots
  (globs, sparkles, confetti, ...) stop; the guns go; the ink trails are dropped (CrateInk's `<key>:Trail`); the crate
  and its card play on; GetState says Lite. One way: nothing is created after play, so a Lite show stays Lite
  (`SetLod("Full")` = false), and CrateInk's one-shots never pile up on a resume. A downgraded show has no beam (a Full
  build has none of its own).
- **Koi** (`tools/r6_koi_1.py`, 1528526633 → 1839935666): `ctx.LiteNow()` (false until SetLod "Lite"): from its next
  Step the koi spirits, the chest's GlowLight and the gun stop.
- **CrateController** (`tools/r6_cratectl_1.py`, 753494168 → 2552166469): the switch; `opts.LiveLod`; the entry keeps
  the LOD the show really took (`SetLod` false = it keeps the old one).
- **CrateReveal** (`tools/r6_cratereveal_1.py`, 135846816 → 1710210953): the card's Enabled, height and stroke are
  written only when they change (same picture; the Mythic gradient still moves every frame). No switch: nothing
  players can see changes.

### 3. client_ui_meta #32, client half: the coin chip reads the server's balance
- audit-server's R8A (R6-6): a successful CrateResult carries `Balance` (the opener's coins after the open, duplicate
  refunds included).
- **InventoryController** (`tools/r6_invctl_1.py`, 1772393615 → 4190780433): the opening keeps `data.Balance` (a
  number only) and hands it to the crate frame with its request.
- **CrateController** (`tools/r6_cratectl_2.py`, 2552166469 → 615736559): the frame's Begin info carries it.
- **CrateOpenScreen** (`tools/r6_crateopen_1.py`, 426073869 → 2124096705): the summary's chip counts to `Balance` when
  the answer had it, else to the coins at the open + the refunds as before. Same picture whenever the old sum was right.
- No switch: an answer without Balance (an older server, its rollback) = today's chip. The refusal wording ("Couldn't
  open it. Nothing was spent", IC.Flow) stays the user's, untouched.

### 4. client_ui_lobby #26: the lobby's boot order (switch, default OFF)
- **What was wrong.** The lobby (screen, keys, SPAWN, and so the loading screen's "Lobby" stage) starts only after five
  screen waits in a row. UiScreens binds its templates A-Z one per frame, so WeaponShopScreen / WeaponsScreen come
  near the end and hold the lobby on a slow client.
- **LobbyController** (`tools/r6_lobbyctl_1.py`, on the live 1998940116 = the Gamemode Selector's after-copy →
  3045770531): the attribute `StartEarly` on the LobbyController ModuleScript (unset = today's order) starts the lobby
  once LobbyScreen is bound; the other four are waited for and bound in their own thread behind it, each one bound after
  the start through catchUp (the late-screen path), then the card / HUD / gift picker / lobby entry, then the
  tracker's Watch. No LobbyScreen in time = today's order (no second wait).
- **Slow-boot check** (playtest 01:45:23-01:49:24Z, both locks; one run each). A temporary Studio-only LocalScript
  `ReplicatedFirst.AuditSlowBoot_R6` (`r6/AuditSlowBoot_R6.client.lua`: every client frame burns 150 ms for 30 s, ~6
  fps, and logs `[R6SB]` times) was made right before Play and destroyed right after the second Stop; the attribute
  was set for run B only and removed after (both checked: probe gone, `StartEarly` nil).

  | run | LobbyScreen bound | lobby started | WeaponShop / Weapons bound | UiScreens all bound |
  |---|---|---|---|---|
  | A, StartEarly unset (today) | 6.84 s | 10.66 s (waited 3.8 s for WeaponsScreen) | 10.23 / 10.66 s | 9.4 s after its start |
  | B, StartEarly = true | 6.82 s | **6.82 s** (the same frame) | 11.54 / ~12.1 s, then "bound late" x2 + "lobby screens bound behind the early start" | 11.5 s |

  Run B after the boot: Started, Shown LobbyScreen, nothing late, history wait: x5; DevBridge Open "Weapons" showed
  WeaponsScreen (bound late) and Back returned to LobbyScreen; no LobbyController / LateScreens error or warning in
  either run (only engine asset / HTTP noise and the server's bot-movement security notes). **Safe.** Trade-off seen
  in run B: UiScreens finished ~2 s later (the early lobby's work shares the starved frames), so WEAPONS was ready ~1.5 s
  later while the lobby, SPAWN and the keys were ready 3.8 s sooner. Recommendation (R6-11): turn it on after a
  slow-phone live check; the switch stays off.

### Specs (ServerStorage.Tests.Audit.Lobby)
- `CrateLiveLod.spec` (new): off by default; SetLod Lite on a Full Default show (no gun / particles / glow / light /
  splats / heavy one-shots, the card and the opening stay, one way); a Lite build; a Koi show set Lite (spirits, light,
  gun); the controller's switch and the entry's LOD; the card's write-on-change.
- `CoinBalance.spec` (new): the CrateResult's Balance reaches the request (none / a non-number = none), the frame's
  Begin, and the chip (Balance; no Balance = the old sum; Balance = coins = no count).
- `BootOrder.spec` (new): StartEarly ships off; the early branch's shape.
- Window 01:43:08-01:49:24Z: batch_R6 (8 pushes, 7 scripts, every compile gate passed) LIVE 01:43Z; specs installed;
  runs: Audit/Lobby/CrateLiveLod **6 / 0**, Audit/Lobby/CoinBalance **3 / 0**, Audit/Lobby/BootOrder **2 / 0**; pinned:
  Crates/CrateShow 19 / 0 (CrateShow + CrateShowKoi), Crates/CrateController 14 / 0, Crates/CrateFrame 9 / 0,
  Crates/CrateOpenScreen 11 / 0, Inventory/CrateHandoff 7 / 0, Lobby/LateScreens 13 / 0 (84 / 0 in all).
  `push/check_r6.lua`: 10 / 10 at their after-checksums; `LiveLod` false, `StartEarly` unset.
- audit-server confirmed `Balance` live at 01:2xZ (CrateCore 400624631; Inventory/RequestOpenCrate 14 / 0).

### Rollback
`rollback_r6.lua` (7 scripts, gated on the round-6 after-checksums, all or none) puts them back to their
pre-round-6 live copies (`base_r6/`). ORDER: `rollback_r6.lua` FIRST (it holds LobbyController on top of the Gamemode
Selector's hunk) → the Gamemode Selector's `lead/rollback_hunks.lua` → this session's `rollback.lua`.

### Records
- Round-6 copies: `base_r6/` (each script's pre-round-6 live copy: LobbyController = the Gamemode Selector's after-copy
  1998940116, InventoryController = after/ 1772393615, the crate scripts = before/) and `after_r6/` (live at 01:43Z);
  `after/` keeps the pre-round-6 after-copies the main `rollback.lua` is gated on. Hunks: `tools/r6_*.py`; batch
  `push/batch_R6.lua`; check `push/check_r6.lua`; the probe `r6/AuditSlowBoot_R6.client.lua`; the pulled sources
  `r6/pulled/`. Decisions: `../DECISIONS_OVERNIGHT.md` R6-9 (#31), R6-10 (#32), R6-11 (#26).

## Round 7 (2026-11-14; `../ROUND7.md`, the "audit-lobby-ui" list: phone / touch)

Every change ships OFF: each switch is a boolean attribute on its ModuleScript (unset = today), so it can be turned on
in Studio without a code change; the look stays the user's design. Previews: `round7/` (README + six pictures, each
switch OFF vs ON on an iPhone 15 in landscape, drawn from the code's own numbers: Studio's capture tool returns images
only to the chat and macOS screen capture is not allowed here, so no pixel screenshots could be saved).

### Window and results
- Window 04:39:55-04:46:07Z (studio f5befaa2, Edit only): batch_R7 (7 scripts) LIVE 04:41Z, every compile gate passed;
  the spec's first run failed 3 of 8 and showed two facts, measured right after: **a ScreenGui with IgnoreGuiInset = true
  IS DeviceSafeInsets** (Roblox maps the legacy flag onto ScreenInsets; a new ScreenGui is CoreUISafeInsets), so the
  code-built toast, stick, emote wheel and crate overlay were never under a notch; and **GUI offsets are whole px**
  (UDim2.fromOffset(20.71) = 20, a 43.3 px area). Fix-ups LIVE 04:4xZ: `tools/r7_partytoast_2.py` (header says what
  SafeTouch really adds; hitBoxes rounds up: 4188432848 → 2406276730), `tools/r7_walktouch_2.py` (header: the switch only
  places the base; 1622325017 → 3622966451), `tools/r7_emotewheel_2.py` (hitExtra rounds up; 4184028985 → 1109528424);
  the spec's off-case expectations corrected (1969205524 → 1212286809).
- Runs: Audit/Lobby/TouchSafe **8 / 0**; pinned: Social/PartyClientR2 16 / 0, Lobby/LobbyPlate 23 / 0, Hud/Emote 25 / 0,
  Equip/EquipViewV5 40 / 0, Equip/EquipControllerV4 10 / 0, Lobby/MissionsScreen 27 / 0 (149 / 0 in all). The check:
  8 / 8 at their after-checksums, every switch unset, no spec folder left behind.
- Measured for the previews (Studio, pure layout code): the Missions phone layout (Scale 0.775 / 0.734 on the full /
  safe iPhone 15 screen; DAILY 14,296,276,60; RESET 14,364,248,57; BACK 14,437,176,58 canvas px), the emote names and
  offsets (Wave, Cheer, Dance, Point, Laugh, Salute; 175 / 177.5 x 87.5 design px), the crate opener UI (Minimal = true,
  OpenerUi Auto, CrateOpenScreen registered), UserInputService.PreferredInput present (KeyboardAndMouse here).

### client_ui_lobby #42: the invite toast and the touch stick (2 switches)
- **PartyToast** (`tools/r7_partytoast_1.py` + `_2`, 2365296761 → 2406276730), attribute **SafeTouch**: the gui is
  notch-safe already (IgnoreGuiInset = true is DeviceSafeInsets; the switch also sets it explicitly); ON measures the
  no-lobby spot in the gui (the whole viewport put it past an inset gui's edge) and adds the promised 44 pt touch areas: two invisible TextButtons over ACCEPT / DECLINE (`PartyToast.hitBoxes(k)`: at least 44 screen px
  each way at the toast's scale k, from 4 design px above the bars down so the invite text is never a tap target,
  ACCEPT growing left and DECLINE right, never across the gap's middle; whole design px), visible on touch only,
  running the same Press. On a phone (k 0.473) the bars draw 61 x 16 / 56 x 16 pt; the areas are 63 x 44 / 58 x 44 pt.
- **WalkTouch** (`tools/r7_walktouch_1.py` + `_2`, 1077325263 → 3622966451), attribute **SafeInsets**: the gui is
  notch-safe already (IgnoreGuiInset = true), so JUMP was inside the safe area (no change). ON places the stick's base at
  the touch position minus the gui's AbsolutePosition (the usual input-to-gui conversion): under the thumb where the gui
  does not start at the screen's corner (a notch on the left); whether today's base is off there depends on the touch
  position's origin, which a notched phone has to confirm. JUMP (92 pt) and the base (140 pt) are over 44 pt already.
- Not moved to templates (the finding's other half): both are code-built on purpose (runtime guis), and their
  IgnoreGuiInset = true already gives them the templates' DeviceSafeInsets.

### client_ui_meta #24: the emote wheel (1 switch)
- **EmoteWheel** (`tools/r7_emotewheel_1.py` + `_2`, 2205479351 → 1109528424), attribute **TouchTargets**: on a touch
  screen each option gets an invisible `Hit` TextButton over it, at least 44 px each way (`EmoteWheel.hitExtra(f)`, whole
  px; Resize keeps
  it, Render arms it with the option); `EmoteWheel.ForceTouch` (specs / previews) makes them on any screen. On an iPhone
  15 the options draw at 55 x 23 pt; their areas are 55 x 44 pt and never overlap (20 pt between rows). Nothing drawn
  changes.
- **EmoteController** (`tools/r7_emotectl_1.py`, 3791946847 → 437627022): a tap on `Hit` is the same pick.

### client_ui_meta #36: the loadout frame's way back on touch (2 switches)
- **Checked:** the live lobby never opens the Join frame (LobbyScreen's SpawnAction = "Matchmaking": PLAY opens the
  Gamemode Selector; Join only via a direct Spawn), and the match server's Respawn / Prematch frames close by
  themselves (respawn cover, phase change) and need no Back; the death screen's LOBBY stays above the frame (the frame's
  gui is under every other screen). So no touch dead end today.
- **EquipController** (`tools/r7_equipctl_1.py`, 988862406 → 3935595456), attribute **TouchBack**: for the rollback path
  (SpawnAction "Deploy"), under a Join frame the existing dim behind it (EquipBackdropDim) is made a TextButton and a tap
  on it is BACK, as Backspace / pad B are (no new UI). Respawn / Prematch dims stay plain frames, so taps there still
  reach the world.
- **EquipViewV5** (`tools/r7_equipv5_1.py`, 334877282 → 2056581855), attribute **PhoneTouchOnly**: the phone layout
  also needs a touch-first screen (`EquipViewV5.touchScreen()`: UserInputService.PreferredInput when the engine has
  it, else touch with no mouse), so a short PC window keeps the PC layout. ForcePhone (specs) still wins.

### client_ui_meta #8, the lobby screens (1 switch, 2 closed)
- **PassScreen** — **Missions** (`tools/r7_missions_1.py`, 203999892 → 1192103110), attribute **SafeInsets**: bind sets
  the bound PassScreen to DeviceSafeInsets (the only lobby screen on None; its phone layout's DAILY / RESET / BACK sat
  11 pt from the glass, under the notch band; ON: 69 pt). The whole screen, its dark panel too, then sits inside the
  safe area (the bands show the lobby behind): the user's call. The template is not touched.
- **The crate overlay** — closed, no change: the live lobby is Minimal (MinimalStyle.isMinimal() = true) with OpenerUi
  Auto and the CrateOpenScreen frame registered, so the opener sees the frame (a DeviceSafeInsets template) and the lobby
  feed uses the kit toast; and the overlay's own gui sets IgnoreGuiInset = true, which is DeviceSafeInsets anyway.
- **The Inventory's top-bar box** — closed, no change: the live Inventory (Look = Pages) never draws InventoryLayout's
  fixed TopBar box (only the replaced 11-05 Final look did); the Pages screen is DeviceSafeInsets, its top-left holds
  nothing tappable (coins / gems are top-right, BACK bottom-left inside the safe area).

### Specs
`Audit/Lobby/TouchSafe` (new, 1212286809, 8 / 0): every switch ships unset; PartyToast.hitBoxes at five scales (44 px, the gap, below the
body bar); the toast with / without SafeTouch (insets, areas on touch only, sized for its scale); WalkTouch's insets;
EmoteWheel.hitExtra and the Hit areas (sized, armed with the wheel); EquipViewV5.touchScreen; Missions.bind with /
without SafeInsets (the template untouched). TouchBack needs a live Join frame (not spec'd).

### Dead-code scan (round 8 B, FYI from dead-code-scan, 02:4xZ)
Nothing of mine removed (the scan removed nothing; checksums and rollback gates untouched). Six of my modules are never
loaded by the running game but still have spec readers, so they stay and the call is the user's
(`../dead_code/REPORT.md` list A): LobbyController.Screens.LoadoutScreen (233048917) and LoadoutEditScreen (3727950313),
replaced 10-13 by WeaponsScreen, read only by Tests.Lobby.LobbyScreens (kept by the 11-12 pick); and four StandIn test
templates in client code (~77 KB): InventoryController.InventoryFinalStandIn (1969384313), InventoryPagesStandIn
(2771588269), LobbyController.Screens.ShopFinal.StandIn (1069185873), ShopPage.StandIn (742217285). If the user wants
them moved under ServerStorage.Tests, that restructure is mine (their specs' require paths move with them).

### Records
- Copies: `base_r7/` (the pre-round-7 live copies: PartyToast, EquipController, EquipViewV5, Missions = after/; WalkTouch,
  EmoteWheel, EmoteController = before/) and `after_r7/` (live 04:4xZ). Hunks `tools/r7_*.py` (two rounds for PartyToast,
  WalkTouch, EmoteWheel); batches `push/batch_R7.lua` + `push/batch_R7b.lua`; check `push/check_r7.lua`; previews
  `r7/make_previews.py` (+ `r7/measured.json`); the read-only numbers `r7/measure.lua`. Rows R7-6..R7-11.

### Rollback
`rollback_r7.lua` (7 scripts back to `base_r7/`, both rounds, all or none; checked offline) FIRST, then
`rollback_r6.lua`, then the Gamemode Selector's `rollback_hunks.lua`, then `rollback.lua`.

## Follow-ups (not done; Studio paused after 22:34Z for memory)
- DONE 2026-11-13 03:47Z (studio 92e99a15-…): audit-server's new StoreService refusal "BalanceFull" (server_meta #29) now
  reads the Shop page's existing Full line ("You can't hold any more of these"; the lead: no new wording) instead of the
  generic "Purchase didn't go through, you weren't charged". ShopView round 3 (`tools/w3_shopview_3.py`): 4220906053
  (62657) → 1860536681 (62826), `PAGE_REASONS.BalanceFull = PAGE_REASONS.Full`; spec Audit/Lobby/ShopReasons created
  (1574280040, 1297 bytes); rollback.lua rebuilt with it (41 scripts, `tools/rollback_order.txt`).
- New custom-room reasons (CreateCooldown, MatchInProgress, NotInMatch) belong to audit-hud-ui's Menus Room screens.
- Lobby/LobbyDrips + Lobby/LobbySpawnShine: rerun with Studio in front (timing under load; not my scripts).
- D5 + batch H on screen at PC / phone / console sizes (texts, CONTENTS toggle, the gem confirm) in a playtest.

## Needs the user
- (Round 7, R7-6..R7-11) the six phone / touch switches (round7/README.md + pictures): each is an attribute on its
  ModuleScript; the stick's base (R7-7) and the notch bands need a notched phone to confirm.
- (Round 6, R6-11) The lobby's early start (`StartEarly` attribute on the LobbyController ModuleScript): safe in a
  Studio slow-boot run; recommended ON after a slow-phone live check. (R6-9) `CrateController.LiveLod`: ON only if
  crowded crate openings cost frames; a downgraded show keeps its crate and card only.
- D5's on-screen texts (bold in the D5 section) — the user may prefer other wording; each is one string in one hunk.

## Rollback
**Order since round 7 (2026-11-14):** `rollback_r7.lua` (7 scripts: PartyToast, WalkTouch, EmoteWheel, EmoteController,
EquipController, EquipViewV5, Missions) FIRST, then `rollback_r6.lua` (7 scripts: CrateShow, Styles.Koi, CrateReveal, CrateController,
CrateOpenScreen, InventoryController, LobbyController back to `base_r6/`, all or none, gated on the round-6
after-checksums) FIRST, then the Gamemode Selector's `reference/gamemode_selector/build/lead/rollback_hunks.lua`, then
`rollback.lua` below (72 scripts since round 4). The round-6 specs (Audit/Lobby/CrateLiveLod, CoinBalance, BootOrder)
stay, like the others.

`rollback.lua` (paste into execute_luau, Edit): every script above back to its `before/` copy, all or none. It refuses to
change anything unless every script is at its after checksum (or already back at its before checksum); `DRY_RUN = true`
checks everything and changes nothing. Built by `tools/mkrollback.py` from the hunk files in `tools/rollback_order.txt`
(every `tools/h_*.py`, then the D5 ones in landing order; checked locally: after → before byte for byte). It now covers
69 scripts (D5, Modular A + B + C, the overnight decisions, the three dead-spec rounds, the skips re-read and round 4:
window A's PerfProbe labels + Party, the 30 perf scripts with pf_weaponsfinal2 for WeaponsScreenFinal); 302197 bytes;
`push/rollback_dry.lua` is the DRY_RUN copy (rebuilt 22:0xZ) and `push/rollback_check.lua` (rebuilt by
`tools/mkcheck.py`) the small live checksum check (**69 of 69 at after, 21:59Z**). Peers who stack on these scripts
later (the Gamemode Selector build: LobbyController / GamemodesController / MatchmakingController) roll back first. The new specs (Audit/Lobby/*) are not removed by it.
Row 9 (12 Image properties, not scripts) has its own: `push/row9_rollback.lua` puts 106704634675254 back wherever
79115521440368 is still set; then set `reference/party_ui/build/art/ASSETS.json` `"party_back"` and
`build/code/template_party.lua` `back` back to "rbxassetid://106704634675254" (the old id is named in that line's comment).
