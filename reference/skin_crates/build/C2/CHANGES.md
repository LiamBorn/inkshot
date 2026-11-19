# Skin crates build: helper C2 (client controller + opener UI), 2026-10-12

Area: CONTRACT.md §1 C2. Port 8875. Local copies of everything below are in `code/` (exact sources, checksums match
Studio). Nothing existing was edited: only new scripts.

## New scripts (WIP place)

| Script | Checksum (local copy in `code/`) |
|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.CrateController` (Loader unit, deps UIController) | 2821036713 |
| `…CrateController.CrateOverlay` (opener UI) | 3515432996 |
| `…CrateController.CrateFeed` (feed line parse / route / timing) | 2296160443 |
| `…CrateController.CrateLod` (pure LOD choice) | 2613882910 |
| `ServerStorage.Tests.Crates.CrateController.spec` (`code/CrateController.spec.lua`) | 234554979 |

## Behaviour

- **Notify listener** (Init, `Net.Client.On("Notify")`, like QuestController's PlayerDataSync; no hot file touched):
  `CrateShow` -> `HandleShow`, `CrateFeed` -> `HandleFeed`.
- **Shows**: played while `Deployed ~= true`; `Pedestal` only for the opener, `OriginCFrame` = `Workspace.InkLobbyStage.PedestalTop`
  turned flat toward the camera (LobbyView's camera sits on the stage's LookVector, 17 studs out; if the camera is
  > 60 studs away the part's own LookVector is used). Duplicate SessionIds and finished shows are skipped; a late one
  starts mid-show. Deploy -> every handle `:Stop()` + overlay cleared. One `RunService.PreRender` connection steps
  all handles (`handle:Step(serverNow)`), the overlay and the waiting feed lines; a show is dropped at End + 0.5 s
  (or `IsDone()` after End).
- **opts** passed to `CrateShow.play`: `IsOpener`, `Lod`, `OriginCFrame` (Pedestal), `Clock`, `OpenerPosition`
  (a **function** returning the opener's chest: walker root + 0.6, else pedestal + 3.2, else Origin + 3.6), `Folder`
  (env hook, nil live = CrateShow's default). No `OnOpen` / `OnEnd` (the overlay times itself from CrateMath).
- **Opener camera shake** (`handle:Shake(now)`, C1): added in PreRender on top of the lobby camera's own write
  (LobbyWalk / LobbyView write their shot every frame from their own state), the previous offset taken back out when
  nobody moved the camera since, so it never piles up; opener only, off under reduced motion; kill switch
  `CrateController.CameraShake = false`.
- **LOD** (`CrateLod.choose`, every 0.25 s): own show Full; others nearest first Full within 110 studs while < 3 Full
  (the own one counts), Lite to 220, none beyond (handle stopped; restarted mid-show when back in range); 10-stud
  hysteresis. Full <-> Lite on a running show only via `handle:SetLod(lod)` if CrateShow has it (else ignored).
- **CrateOverlay** (ScreenGui `CrateOverlay` in PlayerGui, DisplayOrder 45, IgnoreGuiInset, ResetOnSpawn false; built
  on first use; an opening's cards built at Begin, Step only writes properties):
  - slam text Epic+ ("EPIC!" 1.6 s, "LEGENDARY!" 1.8 s, "MYTHIC!" 2.0 s with a gold/pink/cyan sweep) from Open, ui.js
    `slam` curve (2.2 -> 1 back-out pop, fade last 25 %), FredokaOne 100 x UIScale 1.2, dark stroke;
  - edge burst Legendary+ (1.1 s / 1.3 s): CanvasGroup with a 4-edge gradient vignette + 6 blobs (3 circles each) and
    drips on the top blobs, ui.js `edgeBurst` timing; skipped under UiFx reduced motion;
  - results strip for 2+ crates: "UNBOXED ×N", cards best first (ties in drop order), rarity border / glow / pill,
    the HUD's white sketch gun (`MatchHud.WeaponIcon.Set(…, "Sketch")`, tinted with the skin's placeholder colour,
    lifted on dark skins), skin name, short gun name, "+<refund>" tag on duplicates; in at Open + 1.4 s (0.6 s,
    per-card back-out), out at End + 2 s (0.45 s slide).
  - Sizes in the preview's 1920x1080 px through UIScale: screen height / 1080 (x1.3 on screens < 700 px high), the
    strip also limited by the screen width.
- **CrateFeed**: parsed from `Text` ("<Name> unboxed <Gun> | <Skin>", else built from SkinId). Held until that
  opener's crates open (+0.35 s, from the CrateShow seen just before; capped 15 s). In the lobby: the overlay's
  feed pill (ui.js `feedPill`, top centre, 4 s, one at a time). Deployed: `UIController:ShowCallout("Toast",
  { Text, Duration = 4 })` = the match HUD's notification pill (public API, no edit). The opener's own line is skipped
  in the lobby (the slam + strip say it).
- **DevBridge** (Studio, running client): `State`, `Stop`, `Preview { CrateId, Count, Rarities?, AsGuest?, Dupes? }`
  (fake payload in front of the local walker with CrateMath.layout / dropOrder, else Pedestal; "Mythic" in Rarities
  uses a Legendary skin labelled Mythic; also routes a feed line when Best >= FeedTier).

## Hook wanted from a hot file (not done)

- `LobbyController`: a public `LobbyController:Notice(text, kind?)` forwarding to its `overlayNotice` would let the
  lobby line use the lobby's own notice label. Not needed: the overlay pill is the designed look (ui.js feedPill).

## Verification

- `Crates/CrateController`: 14 / 0 / 0 (incl. an end-to-end run through C1's real CrateShow into a spec folder:
  play, step Drop -> Melt, cleaned to 0 parts). `Loader` 21 / 0, `Contracts` 19 / 0 (new unit, nothing pinned).
- Edit-mode integration (fake env, real CrateShow, CosmicVault x10 on the Pedestal path): Playing, Full, phases
  Drop / Settle / Charge / Reveal / Collect / Melt, 1942 instances while running (C1's), 0 left after End.
- Edit-mode captures (StarterGui preview folder, deleted after): slam + burst at Open + 0.22 s, the x10 strip +
  feed pill at Open + 3 s. Mythic sweep not captured (another session held the viewport).

## Not checked live (needs a playtest: lead)

- Real Notify flow from CrateService (admin `opencrate`), the walker-based placement, late join, deploy mid-show.
- The camera shake on the real LobbyWalk / LobbyView camera; the overlay over the lobby screens (the strip sits over
  the bottom lobby plates for ~8 s); phone sizes (strip x10 at 844x390 = cards ~74 px wide, names ~10 px).
- Pedestal path: crates land 9-14.5 studs toward a camera 17 studs out (they may sit low in the shot, and the
  pedestal floats: no floor under them). Contract placement, flagged for the lead.
- The Mythic slam sweep look.

## Rollback

Delete `Client.Controllers.CrateController` (and its spec). Nothing else references it.
