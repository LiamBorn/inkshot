# Lead integration notes (weapon showroom, 2026-10-08)

## Contract modules (created before the streams started)
| Script | Checksum |
|---|---|
| `ReplicatedStorage.Shared.Config.Rarity` (new) | 391595829 |
| `ReplicatedStorage.Shared.Config.BundleCatalog` (new; stream B owns it since) | 238763190 at creation |
| `StarterPlayer…LobbyController.Showroom` (new API stub; stream D replaces the internals) | 1943147917 (stub v2) |

Sources: `code/new/Rarity.lua`, `BundleCatalog.lua`, `Showroom.lua`.

## Spec counts and types, after stream B's report
`ChangeHistoryService:TryBeginRecording` returned nil (as for the streams), so these edits have no undo waypoint.
Roll back by reverting the lines below.

| Script | Before → after | Change |
|---|---|---|
| `ServerStorage.Tests.UIKit.Contracts.spec` | 163561066 → 72045335 | REQUESTS + `RequestStorePurchase` (StoreService / StorePurchaseRequest); validators 7 → 8; screens 12 → 14 |
| `ServerStorage.Tests.UIKit.UiScreens.spec` | 3761933358 → 587283525 | 12 → 14 (comment, two test names, the count) |
| `ServerStorage.Tests.UIKit.Integration.UiTemplatesLive.spec` | 2073806110 → 4045218014 | `report.Screens >= 14` |
| `ReplicatedStorage.Shared.Types.Player` | 590314249 → 1990717108 | `ProfileView.WeaponKills`; the Exists comment now says CatalogKeys |
| `ReplicatedStorage.Shared.Types.Match` | 2081422255 → 1866066735 | `CombatantResult.WeaponKills` |

`UIKit` filter after the edits: 97 passed, 1 failed, 1 skipped. The failure is `UiFx > Button` timing, a known
failure while Studio is in the background (memory: re-run with Studio in front).

## Peer sessions
- "UI element tweening (fork 3)" ran a 5-min HUD playtest mid-build. No errors from our areas; 14 screens bound.
- Its GameplayPolishing2.0 checksums: GameplayScreen 776056732, HudScreens.spec 982137980, HudPolish.spec 1695422618.

## After all four streams reported
- Full suite (Edit mode; Studio in the background, so TweenService didn't advance): **3431 passed, 7 failed, 89 skipped**.
  - Six of the failures are the known no-drawing timing specs: LobbyDrips, LobbySpawnShine ×2, UiFx Button ×2, UiFxOoze.
  - The seventh is the peer's new `HudScreens` feed-pill test, a slide tween check with no drawing probe. I told the peer
    (fork 3), who is adding the probe.
  - No failures came from the showroom streams.
- Room input (`LobbyController.Showroom.Input`), 3047393029 → 2389558124 → **1984634385**:
  - Gamepad View is back on D-pad up, as in PLAN §7. My R3 detour was undone after C's report showed it didn't need it.
  - New pure `Input.routeWhileSelected`. While a GUI object holds the gamepad selection (the gift picker over the room),
    keys pass to the GUI and Exit stays the room's. A trigger release still reaches the room, so the gun never keeps
    firing. This closes stream C's request to D.
  - `ShowroomRoom.spec` 3460752700 → 3640995282 → **2928595287**. It now checks DPadUp = View plus the routing rule:
    37 passed / 0 failed.
- Two LobbyController edit attempts (HUD intro timing) were refused by their anchor checks because stream C had already
  done that change. Nothing was written.

## Integration playtest 1 (2026-10-08, ~10 min; the peer agreed)
Screenshots are in `playtest/`.

| Check | Result |
|---|---|
| Server boot | 31 units, including StoreService; no errors. Studio profile migrated to **schema v5** |
| Card on join | Popped by itself after the lobby intro (`Popup = Done`). Countdown 99D 02H 19M ticking; NEW!; SOON (product ids 0); close X; lobby chest button top-right, clear of the avatar (`playtest/1_card_on_join.jpg`) |
| Inspect (real mouse click) | TV-on, then the room. Camera taken (Scriptable at the ShoulderCam); lighting preset on; your own avatar (`Selection = Own`) holding InkAK/InkAK_Koi; HUD: KOI, LEGENDARY 5★, INK AK, 0 KILLS, the Catalog description, real WeaponStats rows (340 / 34 / 60 / 10 / 30\|100 / Auto) and spread chart; both item tiles with skin renders; SHOULDER view tile (`playtest/2_room_first_camera.jpg`) |
| Test fire | 75 rounds, 75 wall impacts, splats on the back wall, auto reload. The input came from the Studio window, not a script |
| StoreSimulate Buy | PurchaseGranted, copies `InkAK_Koi#1` and `InkPistol_Koi#1`. A replay with the same PurchaseId gives the same single receipt (idempotent). Client card and HUD → "OWNED ✓", notice "Your copy: #0001" |
| StoreReset | Bundle skins and the inbox cleared; the Studio profile is back to not owning the bundle |
| QA/Integration/RemoteFuzz | **5 passed, 0 failed** (includes RequestStorePurchase) |
| Data/Integration | **9 passed, 0 failed** (66 s; dry-run grants; coin purchase undone) |
| Exit (Backspace) | Room closed in 0.8 s, the card came back, Lighting restored **exactly** (every property and effect) |
| Logs | Client: 0 warnings/errors. Server: 11 warnings, all from RemoteFuzz's deliberate hostile payloads |

**Found: shoulder framing.** ShoulderCam (2.2, 6, 0) looked level over the character's head 8 studs away, so the
backpack filled the bottom centre and the gun barely showed.
- **Fix** (after stopping): the match camera's place, from CameraConfig (Boom.Kid 18, Pivot.KidHeight 7.4 + LensLift
  0.6, Pitch.Initial -5.7°) → **ShoulderCam (1.6, 9.8, 9.9)**, a little right so the gun shows, looking at the
  character's chest **(0, 4, -8)**. The character then sits in the middle band, clear of the HUD's bottom row.
- The default aim was the camera's look point, so it's now separate: `Scene` reads `CharacterPoint.AimAt` (0, 5, -46)
  into `Frames.AimLook`, and the Showroom aims from `AimLook`.
- Checksums: Scene 1479976299 → **1720185867**; Showroom 2141358972 → **498809285**; template attributes set; local
  `code/D/RoomBuilder.lua` updated.
- `Lobby/ShowroomRoom` 37/0.

The peer's full suite with Studio drawing, after all showroom changes: **3438 passed, 0 failed, 89 skipped**.

## Integration playtest 2 (2026-10-08; fork 3 had stopped first)
| Check | Result |
|---|---|
| Card on join | Popped by itself (`Popup = Done`) on both joins. Fork 3's "no card on this join" didn't reproduce |
| Shoulder framing | Fixed. The character sits in the middle band, clear of the gift/price buttons and tiles, with the stats card on the right |
| Front view (V) | The Koi AK shows in full, held out to the side |
| Logs | 0 errors from the showroom on client or server |

**Gun hidden in the shoulder view.** From behind, the gun points away from the camera, right in front of the right
arm, so the arm hides it. I tried four other camera spots: 3.4 or 4.6 studs right, a 40° rear-quarter, and a closer
over-the-shoulder. The gun stays end-on and small in all of them, and the closer one puts the character over the
buttons. A real match (playtest 3) looks the same: the character sits bottom-centre and the gun is mostly hidden. The
shoulder view is therefore kept as is, and V / the view tile shows the skin. If wanted, the room can open in Front
instead: that's one line in `Showroom.Open`.

The avatar's "missing head" is the player's own avatar: head asset 15093053680 is a headless-style head, worn with
the Platinum Crown. DisplayPuppet doesn't hide anything.

## LobbyController: F over the bundle card (after playtest 2)
Before, F / gamepad X did nothing while the card was open, though the SPAWN plate under it says "Press F". Fork 3 hit
this too.
- `runAction`: with the card open and the room closed, Deploy checks the routing with only `flow.Deploy` as Busy. If
  allowed and the card's gift picker isn't open, it calls `closeCard(true)` and the normal deploy runs (the same
  `UiFx.Activate(spawn)`). All other lobby keys stay off under the card. The header comment and routingContext
  comment were updated.
- The card's `Backdrop` (Active, full screen) still blocks clicks, so the SPAWN plate can't be clicked under the card.
- Checksum 1269104890 (= stream C's final) → **2035471663**. Rollback copy: `code/lead/before/LobbyController.lua`.
- `Lobby` filter: **202 passed, 0 failed, 1 skipped**.

## Integration playtest 3 (2026-10-08, short)
- The card popped on join. A real **F** key press closed it and deployed: `Deploy` Entering → Idle, `Deployed = true`,
  CombatTextScreen and GameplayHUDScreen shown, and the match rendered normally.
- `bridge:Invoke("Gift")` didn't open the picker. Gifting is off while the product ids are 0, so the
  "picker open → F does nothing" branch is untested in play (the code path is a plain `picker:IsOpen()` check).
- The lobby behind the card captured **black**. Lighting, Atmosphere, Sky, the lobby camera and LobbyView were all
  normal, no full-screen cover was found, and Studio ran at 15 fps in the background. This is likely a capture taken
  while the viewport wasn't drawing (in playtest 1 the lobby showed behind the card). Re-check with Studio in front.
- The playtest stopped on its own after the deploy (not by this session). Maybe the user stopped it.

## Found in Workspace (Edit), not ours: left alone
- `Workspace.Model`: VFX parts at y ≈ 3004–3008, z −24…−52, i.e. inside the showroom room's space, between the
  character and the back wall. Two TrailUno parts with Trails (×4 in all), spark emitters (Meh32 / SparksLinger /
  specs233) and ChocoVFX puddle drops. Several parts are unanchored. It's not from any stream; it may be the user's
  test-fire VFX work. As a Workspace child it replicates to every server. Fork 3 says it isn't theirs either.
- `Workspace.HudPolishSpec` (Folder, 4 children): fork 3 confirmed it was left by a HudPolish.spec run that failed
  midway, and removed it.

## The room opens in the Front view (user's decision, 2026-10-08)
The user chose this after playtest 2: from behind, the right arm hides the gun.
- `Showroom.Camera`: new `Camera.OpenView = "Front"`. `Camera.Views` (V / view tile order) is now **Front → Shoulder
  → Item → Front**, so one press reaches test fire. Header comments updated.
- `Showroom`: `Showroom.OpenView = Camera.OpenView`, used for the initial state and in `Open`. A **click** (not a
  drag) in Front calls `SetView("Shoulder")`, like the trigger and the touch FIRE button already did; a drag still
  orbits. Header and `ClickTime` comments updated.
- `LobbyController`: the HUD opens with `View = Showroom.OpenView` (tile reads FRONT from the first frame), and
  DevBridge `Showroom { Mode = "Shoulder" }` works now.
- `Lobby/ShowroomRoom.spec`: the cycle test now checks OpenView, `Views[1]` and the new order.

| Script | Before → after |
|---|---|
| `LobbyController.Showroom` | 498809285 → 1572147381 → **4264320389** (comment) |
| `LobbyController.Showroom.Camera` | 1819021016 → **3180164600** |
| `LobbyController` | 2035471663 → **1148095948** |
| `Tests.Lobby.ShowroomRoom.spec` | 2928595287 → **3628126289** |

Rollback copies are in `code/lead/before_front/`. `Lobby` filter: **202 passed, 0 failed, 1 skipped**.

Playtest 4 (the coin-drop session agreed):
- The room opened in Front: camera at FrontCam, HUD `View = Front`, tile FRONT, Koi AK in full view
  (`playtest/6_room_opens_in_front.jpg`).
- Real V presses: Front → Shoulder → ITEM ONLY → Front.
- A real click in Front → Shoulder (camera at ShoulderCam). A simulated drag stayed in Front. The orbit itself
  didn't move: Input reads `InputObject.Delta`, which simulated moves leave at 0. The orbit code is unchanged.
- Backspace → room closed, card back. 0 errors.

## Item Only handles like the Loadout page (user's request, 2026-10-08)
The user asked for this from a screenshot of Item Only: players should turn the gun themselves with mouse, phone,
tablet or console, not click play / pause on an auto-spinning turntable.
- `Showroom.Turntable` was rewritten on the loadout editor's `WeaponPreview` behaviour (same SpinMath):
  - a drag turns it freely, and the release speed carries on;
  - the right stick turns it, with no extra inertia step in the same frame (as in WeaponPreview);
  - scroll / pinch / left stick zoom;
  - SpinMath's idle: after 2 s untouched it eases upright into a slow spin.
  - **Removed:** the pause / play badge, `TogglePause` / `IsPaused` / `badgeAlpha`, and the turntable's own
    20°/s spin. `Flourish` (Celebrate) stays.
- `Showroom.Input`: a held pointer's movement is now `Input.pointerDelta`, the change of its position as
  WeaponPreview measures it (the engine Delta only when the position didn't move). Front orbits use it too.
- `Showroom`: Item drags pass the real time between moves (was a fixed 1/60 s), so the release inertia matches the
  loadout preview. A click in Item does nothing now. `Turntable.new` no longer takes a GUI parent.
- `Lobby/ShowroomRoom.spec`: the badge test was replaced by a drag / inertia / idle / stick test and a
  `pointerDelta` test.

| Script | Before → after |
|---|---|
| `Showroom.Turntable` | 3490607771 → **3723745547** (source `code/new/L_Turntable.lua`) |
| `Showroom.Input` | 1984634385 → **1005011296** |
| `LobbyController.Showroom` | 4264320389 → **3935208143** |
| `Tests.Lobby.ShowroomRoom.spec` | 3628126289 → **1541289419** |

Rollback copies are in `code/lead/before_item/`. `Lobby` filter: **203 passed, 0 failed, 1 skipped**. Studio was
restarted before this change: its MCP id is now `9a725158-b942-4b7a-8952-46ac39d810d5`, and every earlier checksum
survived.

Playtest 5 (the VFX session agreed):
- Item Only opened with the Koi AK and no `ShowroomBadge` GUI.
- A real mouse drag turned it ~87° and tipped it. The release speed carried it on, decayed to 0 in about 2.5 s, then
  it eased upright into the idle spin (`playtest/7_item_only_dragged.jpg`).
- Scrolling zoomed (1.00 → 1.16). A click did nothing: still Item, no badge.
- Backspace → card back, the turntable gun removed. No showroom errors. The only warning was CharacterController's
  `Combatants:WaitForChild("7")` infinite-yield notice during a slow boot (match code).
- **Seen:** a turned gun can reach under the stats card. The turntable is centred on screen at Margin 0.9, while
  WeaponPreview fits the whole model in any orientation (Margin 1.04). Possible follow-up: fit the gun into the
  free area left of the card.

## Item Only fits left of the stats card (user's "yes", 2026-10-08)
- `Turntable.fit(radius, fov, viewport, area?, margin?)` (pure) gives the camera distance and a sideways slide
  (studs: camera right / up). The model's whole bounding sphere (FitMargin 1.06; WeaponPreview uses 1.04) fits the
  free area in any orientation, and the pivot lands on the area's centre. An area under MinArea 25 % of the view, or
  none, means the whole view. `t:Framing(fov, viewport, area)` scales both by the zoom (replaces `t:Distance`).
- `Camera.itemPose(frames, distance, shift?)` slides the pose in camera space, still looking straight ahead.
  `StepInput.ItemShift` was added.
- `Showroom`: new `OpenArgs.ItemArea: (() -> Area?)?` (pcall'd every frame) and `export type Area`.
- `LobbyController.hudItemArea(hud)` gives the live free area:
  - x from 3 % of the width to the StatsCard's left edge − 3 %;
  - y from 7 % of the height (Roblox's buttons) to the Offer group's top − 2 %;
  - corrected for the GUI inset when a ScreenGui doesn't ignore it. It adapts to phones and other aspects.
- Spec: a `Turntable.fit` / `itemPose` projection test (full view, top-left quarter, ignored sliver).

| Script | Before → after |
|---|---|
| `Showroom.Turntable` | 3723745547 → **594376270** (`code/new/L_Turntable.lua`) |
| `Showroom.Camera` | 3180164600 → **3889460566** |
| `LobbyController.Showroom` | 3935208143 → **415164141** |
| `LobbyController` | 1148095948 → **3289072064** |
| `Tests.Lobby.ShowroomRoom.spec` | 1541289419 → **3713342433** |

Rollback copies are in `code/lead/before_fit/`. `Lobby` filter: 203 passed, 1 failed (`LobbyDrips` hover-drip timing:
Studio ran at 4 Hz in the background, a known no-drawing failure that doesn't involve the showroom), 1 skipped.

Playtest 6 (1918 × 1080; StatsCard left edge x 1392; Offer top y 766):
- InkAK in profile, on screen x 391–982, y 256–566.
- After a steep drag: x 353–921, y 174–567.
- InkPistol: x 428–937, y 171–641.
- All of it stays left of the card and above the buttons (`playtest/8_item_only_fit_left.jpg`). No showroom errors.

## Peer change checked (2026-10-10)
- "UI element tweening" added `Client.UI.UiPreload` (3642113439) and changed `UiScreens` (1992219810 → 623853487):
  it preloads the images inside the bound screens, the bundle card and the showroom HUD included. It never shows,
  hides or reparents a screen. Two of their playtests: the bundle card still popped on join (`CardOpen == true`).
- Fork 3 made the Leaderboard & Quests screen live: there are now **18** registered screens (other sessions' match-end
  screens had already taken it to 17). The showroom entries were kept: Keys, ScreenPolicy MonetizationPackScreen
  (Popup 46) and GunPreviewScreen (Menu). New checksums: Keys 3233117273, ScreenPolicy 2976438420, UiScreens.spec
  3676824112, Contracts.spec 3592833854, UiTemplatesLive.spec 2823464906. Their notes:
  reference/leaderboard_live/CHANGES.md.
