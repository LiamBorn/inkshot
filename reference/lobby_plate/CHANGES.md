# Walkable lobby plate (WIP place, 2026-10-12)

## The user's request

> Create a lobby for when a player loads into the game they will have a little base plate for them to walk around in.

Asked and answered (all three recommended options):
- **Shared lobby**: everyone in the lobby is on the same plate and sees each other.
- **The menu stays on screen**: the lobby buttons stay where they are; the camera follows your avatar instead of the pedestal shot.
- **Walk, run and jump only**: no weapons or ink on the plate.

## What the player sees

- On join (and every time they're back in the lobby) the player stands on a round, dark, floating plate (about 96
  studs across) with a glowing lime rim, orange / lime / purple paint splats (the lobby plates' colours), a lit spawn
  pad, a three-step stair, a ramp up to a ledge and two pillars. Low curb, invisible wall: nobody falls off.
- Their own avatar (backpack, holding the selected loadout's primary, as on the old pedestal) runs, stops and jumps
  with the same animation as in a match. Everyone else in the lobby is there too, with a name tag (hidden for players
  wearing a title: the Titles build draws their title instead).
- Controls: **WASD / arrows + Space**; gamepad **left stick + A** (only while no menu button is selected); touch: a
  **thumbstick** that appears where the thumb lands on the left part of the screen plus a **JUMP** button low on the right.
  Camera: drag with either mouse button / a finger on the open 3D area, gamepad right stick, mouse wheel to zoom.
- The lobby menu (LOADOUT / SHOP / SPAWN / settings...) is unchanged and on top. Walking pauses under the settings
  panel, the bundle card, the showroom, while deploying, and on the editor / shop screens (where the avatar steps out
  as before).
- SPAWN deploys as before: the walker goes, the avatar stays where it stood while the ink closes in, then the round.

## How it works

Server: `ServerScriptService.Server.Services.LobbyPlateService` (new unit, no dependencies)
- Start builds `Workspace.LobbyPlate` (`PlateBuilder`, ModelStreamingMode Persistent, attribute `LobbyPlateReady`)
  at `LobbyPlateConfig.Origin` = (0, 260, 2600): >1000 studs past every map's box (spec-checked).
- One **walker** per player whose Player attribute `Deployed == false` (RotationService's lobby):
  `LobbyPlate.Walkers.<UserId>` = HumanoidRootPart (2 x 2 x 1, invisible, CanQuery/CanTouch off) + R15 Humanoid on
  HipHeight 2 (WalkSpeed 20, JumpHeight 7.5). Attributes UserId / DisplayName / CombatantId. Network owner = the
  player (their client runs its physics). Removed on deploy / leave, re-made at the pad when back in the lobby.
- It is **not** the player's Character and not a combatant body: match, damage, paint, bots, movement validation
  never see it.
- Collision groups `LobbyWalker` (collides ONLY with `LobbyPlate`) and `LobbyPlate`: a client moving its walker
  anywhere cannot block or push anyone. A walker off the plate (`Walker.inBounds`: radius + 6, 30 below, 90 above)
  is put back on the pad every 0.25 s.
- Studio DevBridge: `LobbyPlateService.DevBridge:Invoke("State")`, `("PutBack", { UserId? })`.

Client: `LobbyController.LobbyWalk` (new; children `WalkCamera`, `WalkTouch`)
- Implements LobbyView's View interface and wraps a LobbyView: **walk mode** while the plate is there, the old
  **pedestal shot** otherwise (switches to walking as soon as the plate streams in).
- Every walker gets a `CharacterVisualController:CreateDisplayPuppet` (own avatar; the local one holds look.WeaponId);
  each frame (RenderStep Camera - 1, before CVC poses puppets) the puppet's anchor = the walker's feet, and
  `SetState(KidGround / KidAir)` from the humanoid's floor (local) or a ground ray (others). PuppetAnimator reads the
  speed from the anchor's motion, so run / stop / jump animate on their own.
- The local walker is steered with `Humanoid:Move` (camera-relative) + `Jump`; the camera is `WalkCamera`
  (orbit, focus easing, wheel zoom, pulled in front of plate parts).
- Keeps `Workspace.InkLobbyStage.PedestalTop` (an invisible part at the local feet) so FXController's quest coin
  eruption (LobbyAnchor) still bursts from the avatar.
- Titles hooks (Titles build, peer session): `LobbyWalk.current()`, `view:GetAvatar()` (same shape as LobbyView's),
  `view:GetWalkers()`; name tags hidden while the player's `TitleId` attribute is set.

Edits to existing scripts:
- `LobbyController` (1633373475 -> 795667034): the view is `require(script.LobbyWalk).new(...)` (no new top-level
  local: the module is at 199/200) + a header paragraph.
- `CharacterVisualController` (3444379627 -> 3233380924): DisplayPuppet `SetState(stateId)` (KidGround / KidAir only),
  type + handle + header line. Additive.
- New: `ReplicatedStorage.Shared.Config.LobbyPlateConfig`, the service + `PlateBuilder` + `Walker`, `LobbyWalk` +
  `WalkCamera` + `WalkTouch`, spec `ServerStorage.Tests.Lobby.LobbyPlate.spec`.

Local copies: `code/` (all new modules, checksums below), `before/` and `after/` (LobbyController, CVC, LobbyView).

| Module | Checksum |
|---|---|
| LobbyPlateConfig | 4168517481 |
| LobbyPlateService | 3351125344 |
| PlateBuilder | 788372119 |
| Walker | 3725729450 |
| LobbyWalk | 2107467900 |
| WalkCamera | 2107578343 |
| WalkTouch | 3210942310 |
| LobbyPlate.spec | 1262057896 |

## Rollback

- Quick: `LobbyPlateConfig.Enabled = false` -> no plate, no walkers; every client shows the pedestal shot again.
- Full: restore `before/LobbyController.lua` and `before/CharacterVisualController.lua`, delete the new modules + spec.

## Verification

- Specs: Lobby/LobbyPlate 23/0; Lobby/ 188/0; Avatars/ 42/0/1; Character 249/0/2; Loader 19/0; Contracts 19/0.
- Live playtest (2026-10-12, Studio, rotation round on TestArena):
  - Boot: `[LobbyPlateService] lobby plate ready at 0, 260, 2600`; Loader server 35 units / client 25 units, no warnings.
  - Join: Mode = Walk, the walker on the spawn pad, 1 display puppet (own avatar: feet 0.13 above the floor, head
    +4.7, the InkAK in hand), camera 15 studs from the focus, focus centred, `InkLobbyStage.PedestalTop` at the feet.
  - Walking is off while the join's bundle card is open (as the old avatar turning was); Backspace closes it.
  - W 1.5 s + Space: 50 studs forward to the edge wall (stops there), turned to face the walk, jump rise 7.6 studs.
  - A fake second walker (server, wearing bot 8's avatar): its puppet at its feet, name tag "TestWalker", runs (feet
    3.0 studs apart vs 1.2 standing) and jumps (rise 7.6) when moved by the server. Off-screen it updates less often
    (CVC's off-screen LOD), as match puppets do.
  - Walker moved 120 studs off the plate from the client: put back on the pad in 0.23 s.
  - F (deploy): Deployed true, view Off, walker removed, client folder gone, character in the round, no errors.
  - L, L (Lobby): back with a new walker, Mode = Walk, walking on; D moved 17 studs along the camera's right.
- Not seen: the plate's look (Play-mode and Edit-mode captures showed no 3D that day), a real second player, touch
  and gamepad controls, the showroom (Suspend / Resume) and the editor / shop screens on the plate, a published server.
- Titles session's playtest (reported by its coordinator, 2026-10-12): TitleController drew the Developer title over
  the local walker in walk mode (anchored on the puppet's HeadTop). Nothing logged from LobbyWalk or
  LobbyPlateService; the only server warnings were the bots' usual `[Security] Medium Movement.Flight`.
