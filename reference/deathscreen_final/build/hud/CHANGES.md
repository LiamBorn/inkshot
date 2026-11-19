# DeathScreenFinal: MatchHud hooks (ds-hud), 2026-10-21

Session "ds-hud" (MatchHud) of the DeathScreenFinal build (`../CONTRACT.md`, `../../PLAN.md` §5.2, §6.4, §8, §9).
Studio `f25a5253-…` = WIP (placeId 116196356143708), Edit only. Local folder: `build/hud/` (serve.py port 8875).
- `before/`: the sources as pulled (all matched MAP §0.2).
- `after/`: the sources as pushed.
- `ref/`: read-only copies of the neighbours.

Every Studio edit was an exact-string `multi_edit`. After each one the Studio source was checked: its bytes and
checksum match `after/`, and `loadstring` compiles it.

## Scripts

| Script | Before (bytes / sum) | After (bytes / sum) | What changed | Gated by |
|---|---|---|---|---|
| `CC.UIController.MatchHud` (shared with FinalGameplayHUD) | 132208 / 1126930258 (MAP's 130801 / 2282628231 + that lead's 4 hunks) | **143313 / 3662601318** | 16 hunks, see below | the card's own API: every call checks that the method exists; L / Y go to the card only when its `Inspect().Lobby` is up |
| `…MatchHud.RespawnFlow` | 10269 / 3658082944 | **12930 / 2131018033** | reason "Leave": `Facts.Left` / `LeaveRefused`, `Options.OnLeave`, `IsLeaving()`, `LeaveHolds()`, `LeaveWait` 8, `LeaveHold` 3 | only MatchHud's `RequestLeave` covers with "Leave" |
| `…MatchHud.KeyHints` | 5197 / 2448401514 | **6468 / 3584299131** | new action `DeathLobby`: L (KeyBinds' "Lobby", rebind-aware) / pad Y or TRIANGLE (pad-style aware) / "" on touch. `Lobby` unchanged (no pad key) | a new action name |
| `CC.LobbyController` | 115583 / 3811192118 | **116653 / 2985942841** | `computeDeployed` returns true while the LocalPlayer attribute `LeaveCover` (an os.clock() deadline) is in the future; `Start` re-dispatches Deployed when it changes and again at its deadline. No new top-level locals (still 199 / 200) | only MatchHud sets `LeaveCover` |
| `RS.Shared.Config.CameraConfig` | 20589 / 740440295 | **20816 / 4012931970** | D12: `Spectate.FollowPivotHeight` 2.6 → 1.6 | none (a value; DeathCamRig.spec allows 1.5-4) |
| `SSS.Server.Services.RotationService` | 39356 / 2919432417 | **39632 / 1183356265** | E2: `SetRotationPolicy` writes the ReplicatedStorage attribute `QuitCombatLock` (5 when on, 0 when off) | none (one attribute) |

Not changed:
- `…Models.LobbyLeave` (6426 / 2138916268): no change needed.
- `…MatchHud.Preview`: the Death scene works on the new card as it is (checked below). It is 21517 / 615113707
  since the Top 3 build's Results edit; I made no edit there.

### MatchHud hunks

1. **Header doc**: a paragraph for the death screen's LOBBY, and the new API line.
2. **`RespawnFlow.new` options**: `OnLeave = self:_swapToLobby()`.
3. **SplattedScreen host**: `RequestLeave = function(): boolean return self:RequestLeave() end`.
4. **`_hookLobbyKey`**:
   - L calls `self:PressDeathLobby()` first, and `PressLobby()` only when the death screen didn't take it.
   - Pad Y / TRIANGLE: a ContextActionService binding on `ButtonY` at priority **3075**, made only for HUDs that
     auto-step (the live one; specs use `AutoStep = false`). It sits above InputController (3000) and below the
     Equip frame (3100).
   - The binding sinks Y only when `PressDeathLobby()` takes it (a LOBBY is up). Otherwise it passes Y on, so the
     Special gets it exactly as before. A release follows its press.
   - Unbound in `Destroy` (through `_connections`).
   - Why not UserInputService: Y is the Special's ContextActionService input, so UserInputService reports it as
     processed. Also, a rolled-back Equip v2 uses Y for Save at 3100.
5. **New functions after `PressLobby`**:
   - `MatchHud.isMatchServer()`: ServerRole "Match".
   - `MatchHud.leaveLock(sourceKind, diedAt, lock, matchServer)`, pure: `diedAt + lock` for Weapon / Bomb / Special
     and for nil (no elimination message yet); nil for Environment / System, on a match server, or with lock ≤ 0.
   - local `quitCombatLock()`: the `QuitCombatLock` attribute, else 5.
   - local `syncLeaveHold(self, start?)`: sets `LeaveCover` (Live only).
   - `MatchHud.RequestLeave()`: the host call.
   - `MatchHud.PressDeathLobby()`: L / Y.
6. **`deathInfo`**: computes `diedAt` once, then adds:
   - `LobbyLockUntil = MatchHud.leaveLock(event.SourceKind, diedAt, quitCombatLock(), isMatchServer())`;
   - `LobbyAllowed = QuitModel.request(matchId, phase) ~= nil` (a quittable phase of a match with an id).
7. **`MatchHud._swapToLobby`** (RespawnFlow's OnLeave): `Hide(true)`, `DeathCam:Stop(true)`, clears the redesign
   wipe, then remembers "leave:swap".
8. **`stepDeath`**:
   - When the viewer is out of the round in a live phase while `RespawnFlow:IsLeaving()`, it steps the flow with
     `Left = true` instead of `endDeath` (the cover finishes, then the swap).
   - The normal facts get `LeaveRefused` = the row is neither Sending nor Left.
9. **`Step`**:
   - `SetLobbyKey(KeyHints.text("DeathLobby", device))` next to `SetRespawnKey`. It is refreshed on a device change
     and after `KeyBinds.Changed`, which resets `_keysDevice`.
   - `syncLeaveHold(self)` right after `stepDeath`.
   - The Lobby row's `Reset` also waits while `RespawnFlow:HidesHud()`, so the card keeps the row's answer while
     splatted.
   - In the "Splatted" stepScreen, while the card shows: `SetLeave(text, tone)` from `LobbyLeave.label`. When idle,
     text and tone are nil; otherwise the tone is "busy" or "refused".
10. **`Inspect().Lobby.Leaving`**: true while the leave's cover is up.

## Behaviour (PLAN D8-D12, E2, E3)

**The press**
- `TryLeave` on the card (a click / tap, L, or pad Y) calls `host.RequestLeave`.
- `RequestLeave` refuses (returns false) when:
  - the card isn't showing;
  - the stage map is open;
  - RespawnFlow isn't "Dead" (a respawn or leave cover already runs, so `CanRespawn` is false too);
  - `LobbyLeave:Press` refuses (NoMatch / RateLimited / a request already out).
- Otherwise it fires `RequestLeaveMatch {MatchId}` (live).
- Cues: the card plays them (Confirm when sent, Error on a refusal). MatchHud's existing Notify branch plays Error
  when the server's refusal arrives.

**The lock**
- `DeathInfo.LobbyLockUntil` is in server time. The card compares it with its own `_serverOffset`.
- On a lobby server, a gun / grenade / special splat locks LOBBY until splat + `QuitCombatLock` (attribute, else 5).
- A sea / kill-volume / admin splat and every match-server splat leave LOBBY lit.
- The server stays final: a refusal shows "In combat" on the card.

**The way out (D10)**
- Lobby server:
  - The press starts `RespawnFlow:Cover("Leave")`: the respawn's SplatWipe in the player's ink.
  - `LeaveCover` = os.clock() + 3 makes LobbyController hold the round on screen until the cover has covered. The
    hold is cleared on the first Step where `LeaveHolds()` is false.
  - Once the screen is covered and the player is out of the round (`Deployed` false), `_swapToLobby` hides the card
    and cuts the death cam. The lobby applies under the cover, then the wipe opens on it.
  - A refusal (or no way out within 8 s of covering) opens the wipe back on the death card. The exception: if the
    timer's respawn is due by then, the screen stays covered for it, as for a refused RESPAWN NOW.
  - If MatchHud never clears the hold, LobbyController re-dispatches at the deadline anyway.
- Match server: no wipe. The server teleports at once and TeleportScreen / MatchTripController cover it, as for the
  HUD's Lobby key today.

**Keys**
- L (or its rebound key) and pad Y / TRIANGLE reach the card only while it shows a LOBBY: Final mode, not Hidden,
  not under the open map, no menu over the HUD (`_hudAllowed`).
- On today's Jelly / Face cards `Inspect().Lobby` is nil, so L still goes to `PressLobby` (a no-op while splatted)
  and Y still goes to the Special (a no-op while dead: `SubSpecialController.useSpecial` needs `IsAlive`).

**Pad Y is free on the death screen**
- LoadoutSelect (EquipViewV3) binds 1-0, Q / E, LB / RB, X, Backspace, B, and explicitly not S / Y
  (`EquipController` bindInput).
- A respawns, VIEW is the map.
- Only the parked Equip v2 used Y (Save, at 3100, which outranks this binding).

## Checks

**Baseline (before any push)**

| Filter | Result |
|---|---|
| Hud/DeathFlow | 23 / 2 (`:528` HudHidden, `:819` "Covered" vs "Dead") |
| Hud/RespawnGrace | 5 / 1 (`:279` count "2" vs "5") |
| Hud/SplattedScreen | 48 / 0 |
| Hud/HudCues | 18 / 0 |
| InputCamera/DeathCamRig | 8 / 0 |

The failing tests compare against wall-clock time (RespawnAt = now + 5, real `task.wait()` frames). MAP G records
the same failures under load on 2026-10-20. Studio was loaded by several sessions, and its render was paused
(monitor off): a 25-test file took 43 s.

**After the push**

| Filter | Result |
|---|---|
| Hud/DeathFlow | 24 / 1 (the same `:528`) |
| Hud/RespawnGrace | 5 / 1 (the same `:279`, "1" vs "5") |
| Hud/SplattedScreen | 48 / 0 |
| Hud/HudCues | 18 / 0 |
| InputCamera/DeathCamRig | 8 / 0 |
| InputCamera/KeyBindsRuntime | 10 / 0 |
| InputCamera/FlagCarry | 8 / 0 |
| Hud/HudText | 8 / 0 |

These were run with the new SplattedScreenV2 (130365 / 3945611901) already in. The remaining failures are the
baseline's own tests, on code paths these edits don't change (a deployed splat in the live phase).

**Re-run once Studio was less loaded:** Hud/DeathFlow **25 / 0**, Hud/RespawnGrace **6 / 0**. Every filter passes.

**Edit-mode probes (`_G.DsHudProbe`, `…2`, `…3`)**
- On a preview source with today's Jelly card (V2), all as expected:
  - the info's lock = DiedAt + 5, `LobbyAllowed` true;
  - `PressDeathLobby` → false;
  - `RequestLeave` → true; the flow goes cover:Leave → covered; `CanRespawn` false;
  - a second press → false;
  - Ok + Deployed false → left → idle, and the card hides;
  - a refusal → back to Dead ("leaveRefused"), the card still showing, and the row keeps "Refused".
- A stub Final card: `SetLobbyKey("L")`; `SetLeave(nil, nil)` when idle and `("Leaving...", "busy")` once sent;
  "Hidden" → not taken.
- The real Final binder on a clone of `Drafts.SplattedScreen_Final`:
  - gun splat: Locked "[L]" with about 5 s left; L is taken, nothing is sent, and the card shows IN COMBAT;
  - sea splat: Lit; L → sent and Covering "Leave", the card reads LEAVING..., Ok + out → idle and hidden;
  - server refusal: Dead, the card showing "In combat".
- DevBridge Death scene (Preview.new + `Scene("Death")` on the Final clone):
  - Final mode, SPAWN "[SPACE]", count 5;
  - "Splatted by Ink Sniper" with its gun;
  - LOBBY Locked "[L]" with about 5 s left;
  - no screen errors.
- Pure helpers:
  - `leaveLock`: Weapon / nil → +5; Environment / System / match server / lock 0 → nil.
  - `KeyHints.text("DeathLobby")` gives L / Y / "", and `"Lobby"` on a pad still gives "".

## Not verified here (live, lead's playtest)

- The `LeaveCover` hold in LobbyController (Live only):
  - the lobby must appear only once the wipe has covered;
  - check `Players.LocalPlayer:GetAttribute("LeaveCover")` and the RespawnFlow history (`hud:Inspect().Respawn`).
- The pad-Y binding on the live client:
  - `ContextActionService:GetAllBoundActionInfo()` should list `InkDeathLobbyPad…` at 3075;
  - Y leaves only while LOBBY is lit;
  - Y still fires the Special when alive.
- A match server: LOBBY lit at once, then the teleport (no splat wipe).
- `QuitCombatLock` on ReplicatedStorage: 5 once the rotation is enabled on a lobby server.
- The death cam at FollowPivotHeight 1.6: the killer's feet above the centred card.

## Notes / possible follow-ups

- **A sea splat right after a hit.** The server still locks it (the earlier hit), while the card shows LOBBY lit, as
  PLAN §5.2 / §12 accept. A press then costs one wipe cycle and ends on "In combat".
  - Possible refinement: lock an Environment splat that credits a killer too (that implies a hit within
    KillCreditWindow).
  - Not done: the task specified nil for sea splats.
- **`DiedAt` drifts.** Without an elimination message `DiedAt` is "now" at each deathInfo call, so the lock moves
  with it. This is today's behaviour for DiedAt.
