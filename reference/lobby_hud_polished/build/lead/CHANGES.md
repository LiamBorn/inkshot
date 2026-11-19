# LobbyHUDNewPolished — LIVE in WIP (2026-11-02; live playtest passed)

The request: "Now implement the "LobbyHUD" into Studio under the WIP place owned by NightXLiam. 1. Import all the
frames from Figma into Roblox Studio, and make sure they are all scaled for Mobile, Console, and PC. 2. Make sure to
look at the plan of how its Animated, Tweened, and add the effects from the plan", then "Open up multiple
Chats/Worktrees to speed up the process", for `../../PLAN.md` (every ★ of §10, the user's corrections, the top bar
D20–D24, the Matching Bar D25–D27; D6 and D26 open). Contract between the sessions: `../CONTRACT.md`.

Sessions and their records:
| Session | Built | Record |
|---|---|---|
| lhp-import | Figma import `Drafts.LobbyScreen_PolishedImport` (126 parts, 37 pictures, checks at 11 sizes) + runtime template | `../import/CHANGES.md`, `../import/TREE.md`, `reference/lobby_hud_polished_figma_export/README.md` |
| lhp-hud | `LobbyScreen.HudPolished` 93214 / 3043230796 + `.Motion` 18805 / 451964712, spec `Lobby/LobbyHudPolished` 22 / 0 | `../hud/CHANGES.md` |
| lhp-corner | `LobbyScreen.HudCorner` 89013 / 1729457283 (pad View toggles the list, pad B at priority 3055), spec `Lobby/LobbyHudCorner` 27 / 0 | `../corner/CHANGES.md` |
| lhp-matchbar | the Matching Bar: import `Drafts.MatchmakingScreen_MatchingBarImport`, template `MatchmakingScreen_V2` (`../matchbar/template_v2.lua` 14497 / 3993052652), `MatchmakingController.Banner` 35711 / 3616477660 (a `Screen.Bar` branch; the old binder below it unchanged) + NEW `Banner.MatchingBar` 54694 / 2272300200; specs `Lobby/MatchingBar` 30 / 0 (NEW), `Lobby/Matchmaking` 32 / 0 | `../matchbar/CHANGES.md` |

## What is live (so far)

- **Lobby HUD (swapped 2026-11-02 ~02:35 UTC):** `StarterGui.UI.LobbyScreen` is the LobbyHUDNewPolished template (gui
  `Version = "LobbyHUDNewPolished"`, built by `../import/template_v3.lua`, + `LiveSince`, `SpawnAction`,
  `SpawnActionNote` copied from the old screen, + `Screen.Hotbar.Light.Glow` attribute `LayoutDecor = true` set at the
  swap). LobbyHUDNew is parked as `StarterGui.UI.Drafts.LobbyScreen_LobbyHUDNew` (Version "LobbyHUDNew"). Same name,
  same screen count. `HudPolished` sets `UiScaleSelf = true` on the bound clone (FinalSettings' UiScaler leaves it
  alone; UiScaler 11434 / 44336519 by the FinalSettings fs-systems session).
- **Matching Bar (swapped 2026-11-02 ~02:39 UTC):** `StarterGui.UI.MatchmakingScreen` is the Matching Bar template (gui
  `Version = "MatchingBar"`, DisplayOrder 54, its own Enabled / Dock attributes, switches FoundButton "Check",
  Character "Avatar", CardArt "Shape", ModeFit 100, UiScaleSelf true, + `LiveSince`). The 10-20 banner is parked as
  `StarterGui.UI.Drafts.MatchmakingScreen_Banner` (Version "MatchmakingBanner"). Same name, same screen count.
  Figma changed after the plan (lhp-matchbar followed the file): the cancel button is 150 px at 1093–1243 × 94–244 and
  the bar group 661–1243 × 77–244. The "1v1" outline: Roblox centres a UIStroke on the letter edge, so it is an opaque
  pre-mixed fill (#2E2E2E) + a 10 px outline (5 px shows) instead of black 52 % + an outside stroke.

## Code (lead; checksum = (h*31+byte) % 2^32)

| Script | Bytes | Checksum | Was | What |
|---|---|---|---|---|
| `LobbyController.Screens.LobbyScreen` (dispatcher) | 28331 | 2930867930 | 27613 / 4005114055 | gui Version "LobbyHUDNewPolished" + `script.HudPolished` → `HudPolished.new(gui, actions, closeArt)`, before the HudNew branch |
| `Client.Controllers.LobbyController` | 119611 | 3000666570 | 119322 / 2729015171 | `buildLobbyEntry` skips the chest button on the polished lobby (D6: no bundle button; it would sit on the players list) |
| `Client.UI.SoonBubble` | 12699 | 4080232513 | 11780 / 2466117761 | `options.Side = "Right"`: the bubble lands right of the button, tail pointing left (the gems +, PLAN M9 / E7); default unchanged |

Pushes: `push_dispatcher.json`, `push_lead2.json` (gen_push.py, checksum-first both ways, "match, compiles").

## Specs (lead)

| Spec | Bytes | Checksum | Was | Change |
|---|---|---|---|---|
| `UIKit/UiScreens.spec` | 18605 | 4019517305 | 17783 / 3169083434 | the authored-template check knows the polished lobby (party, status, Slot rows, top bar) |
| `Lobby/LobbyLayout.spec` | 13365 | 247722376 | 12590 / 4257385500 | `LayoutDecor` parts may overhang (the glow); the polished Status / TopBar / Players may use Roblox's top strip on the right half (the user's Figma puts them level with it) |

## Tests

- After the lobby swap: `Lobby` 750 / 5 / 1 and `UIKit` 127 / 4 / 1. Fixed: LobbyLayout (glow) and UiScreens
  (template check) → `Lobby/LobbyLayout` 5 / 0, `UIKit/UiScreens` 16 / 0. The rest are the known Studio-not-drawing
  tween flakes (LobbyDrips, LobbySpawnShine ×2, UiFx ×2, UiFxOoze; the Mac's screen was locked): re-run with Studio
  in front.
- **Full suite with both screens live** (2026-11-02 02:39–02:42 UTC): 7065 passed, 8 failed, 94 skipped (158.5 s).
  None is from this build: the six Studio-not-drawing tween flakes (LobbyDrips, LobbySpawnShine ×2, UiFx ×2,
  UiFxOoze; the Mac's screen was locked), the known TestingMap validation, and InputCamera/KeyBindsRuntime
  "HudKeycaps … refresh on Changed" — a stale spec from neither build: the 2026-10-28 old-HUD cleanup (stage 1)
  removed the Reload cap from MatchHud.HudKeycaps.Caps, and KeyBindsRuntime.spec:225 still expects it (traced by the
  FinalSettings lead; it fails alone too; left for the match HUD's owner).
- **Timing specs with Studio drawing** (03:06 UTC, the Mac unlocked): Lobby/LobbyDrips 2 / 0, Lobby/LobbySpawnShine
  4 / 0, UIKit/UiFx (+ UiFxOoze) 36 / 0 — the six full-suite failures were the not-drawing flakes.
- **Live playtest PASSED** (03:07–03:17 UTC, after the FinalSettings build's own playtest; shared `.playtest_lock`
  taken and released; captures in `captures/`, sheet `captures/playtest_sheet.jpg`; ~12 fps, viewport 1464 × 640):
  - bind: LobbyController State `Lobby.Design = "LobbyHUDNewPolished"`, Device PC, Corner live; MatchmakingController
    binder `Design = "MatchingBar"` with the AvatarBust character; DisplaySettingsController `SelfScaled` =
    LobbyScreen + MatchmakingScreen. The join bundle card popped over the lobby once (closed);
  - rest (02): tab bar with LOADOUT lit, SPAWN, party (headshot + +), coins / gems ×0.8, status line (FPS red at
    12 fps: D11), gear, players list "PLAYERS [1 / 60]" with your white row;
  - hover INVENTORY (03): the light glided there in 0.6 s, red ink, icon raised; it glided back to LOADOUT on leaving;
  - gear hover (04): "See more", the list dropped; click (05): the bar opened, "News" on hover, the server line slid
    left, the list stayed dropped; the bar's Settings (06) opened the FinalSettings screen in 1.2 s and its BACK
    returned to the lobby with the bar still open (D24); X closed it;
  - ForceDevice Phone (07): bottom ×1.5, coins ×1.4, top bar ×2.4, ping + FPS only, the list tucked (◀); TV (08):
    everything inside the safe area ×1.12;
  - Duels1v1 queue (real): the bar landed 0.6 s after Join ("Matching."), the bot match formed, the Studio trip ran
    (09), the duel loaded; L → back to the lobby in 2.2 s with the full opening (cue "Open", 10); a second real
    Duels1v1 queue reached "Match found!" with the ✓ shown 4.6 s after Join, then teleported and returned on L;
  - injected QueueStatus Searching (SearchStartedAt −12 s): the bar landed (11: "1v1", the avatar, "Matching.", 0:18,
    pink ✖); the DevBridge ✖ press cancelled and the bar dried away (server: `Queue.Rejected Leave: NotQueued`, as
    expected for an injected search);
  - logs: nothing from LobbyScreen / HudPolished / HudCorner / MatchingBar / LobbyController. Unrelated:
    `rbxassetid://81504106 Request asset was not found` ×3 on returns (no script references it), the known
    `203785492` / `1480607` / `3490098143` asset notes, Security Movement.Flight info on bots.
  - Not seen live: real gamepad / touch input (pad links and touch targets are spec-checked), the 2-player list,
    "Cancelled" and the ✓ in a capture (they last < 1.3 s; Play-mode captures lag ~5 s).
- Side effects: the Studio test profile played two Studio duel trips (no purchases, nothing spent).
- **Deploy-path check** (03:30–03:41 UTC, after the FinalSettings lead reported "SpawnAction Deploy opens the Equip
  screen but never deploys"): with `SpawnAction = "Deploy"` on the PlayerGui clone, Action Deploy opened the Equip
  frame and HudPolished's focus step-back ran (capture 12: bar / coins / party away, the top right at 30 %, SPAWN
  stays as the confirm). A second Deploy with blank slots does nothing BY DESIGN: EquipController's `lock("Spawn")`
  (2026-10-23 "blank join") refuses while a slot is empty and points at it. After picking the four slots (InkAK,
  InkGrenade, TidalSlam + the fourth) the frame auto-deployed: `Deployed = true`, HudPolished cue "Exit" (M15); L
  returned to the lobby with the full opening. Not a HudPolished issue; the old "Action Deploy twice" recipe now needs
  the slots picked first (or Duels1v1 through MatchmakingController). The equip picks changed the Studio test
  profile's selected loadout (EquipController saves every pick into it).

## Rollback

`rollback.lua` (DRY first): each new design goes back to Drafts (`LobbyScreen_Polished`, `MatchmakingScreen_V2`) and
the parked one returns; a pair whose new design isn't live is skipped. No code change needed (the dispatcher's
HudNew branch binds the parked LobbyHUDNew; Banner keeps the old `Screen.Banner` path).

## Size pass (2026-11-03)

Bar / SPAWN / party x1.25, leaderboard x1.3, top bar + status x1.25 as gui size switches, and the leaderboard text
centred (the row bars' 9-slice drew them ~4 px low): `../size/CHANGES.md` (undo `../size/template_undo.lua`).

## The 11-05 bottom bar + Matching Bar (2026-11-05)

The user's edits to Figma 1256:83 ("LobbyHUDNewPolished1"): the bottom bar (gradient trapezoid strip, even 124 px tabs,
LOADOUT lifts 29.3 px) and the Matching Bar (wider status panel under the button, splatted cancel button 4 px up) are
live: `../v2/CHANGES.md` (HudPolished gui `LightLift`; rollback `../v2/rollback_v2.lua`, old screens parked as
`Drafts.LobbyScreen_PolishedV1` / `Drafts.MatchmakingScreen_MatchingBarV1`).

## Open / not done

- D6 (a button for a new bundle): still open; no chest button on this design.
- D26 (the Matching Bar's card art and character): open; the avatar thumbnail + grey card shape are the stand-ins.
- D9 (server city): the geo lookup is not built (needs Allow HTTP Requests + a service); the line shows the country.
- (done 11-03) `../import/template_v3.lua` now sets the glow's `LayoutDecor`.
