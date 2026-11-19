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
