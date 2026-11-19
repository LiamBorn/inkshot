# Admin dashboard: code review findings (2026-10-14)

**Scope.** Every script the admin dashboard build added or changed: the coordinator's (CHANGES.md §2) and the four
helpers' (`agents/{commands,weapons,movement,match}/CHANGES.md`).

**Method.** Read only. No edits and no playtests.
- At review time, Studio was in a peer's playtest. I took a read-only checksum `(h*31+byte) mod 2^32` of the live
  sources in the Server datamodel.
- All 46 listed scripts and all 59 command modules matched the recorded "after" sums, so the local `after/` and `code/`
  copies are what is live. Nobody can edit scripts during a playtest.
- I then read those copies plus the live modules they rely on: SecurityService.DebugCommands, Net, SecurityConfig,
  Remotes, MovementValidator, TurfWarMode and the AdminService Dispatcher.

**Rule.** Line numbers are in the live scripts, which are the same as the `after/` copies. Every finding below was
confirmed by reading the code, except the two in "Uncertain" at the end.

## Ranked summary

| # | Severity | Area | Finding |
|---|---|---|---|
| 1 | **High** | match / commands | Pause Timer, Freeze Bots and Rotation Off are server-wide and never released when the admin leaves. A paused Turf War round can never end. |
| 2 | **Medium-High** | dashboard client | Text over 64 bytes (kick/ban reason, announcement) breaks the DebugCommand schema. The request is dropped and the **admin** gets a `Net.Schema` security report. |
| 3 | **Medium (security)** | commands / movement | Speed or Jump at any value other than 1, including 0.5x, gives the target a **full** movement anti-cheat exemption for the whole session. This works on non-admins too. |
| 4 | **Medium** | match / commands | A power given to a non-admin silently cancels their XP, coins and quest progress every round until someone clears it. The Players page targets "all" by default. |
| 5 | Low-Medium | dashboard config | One-click mass actions on the Players page (default target "all"), with no confirm: Splat everyone, Give 10K coins to everyone. |
| 6 | Low-Medium | commands | `startPowers()`: if PowerEffects.Start throws, Powers.Start never runs. Every hook lookup then scans all players, and leavers keep their powers. |
| 7 | Low | dashboard client | Answers that arrive while the panel is closed are never shown, including refusals (Kick, Ban, Shutdown…). |
| 8 | Low | AdminController | After a timeout, a late reply is credited to the next request with the same command name. |
| 9 | Low | dashboard config | Ban with no length picked: "1 day" is only a placeholder, so the reason lands in the duration slot. |
| 10 | Low | commands / camera | The Spectate power outlives its target. Spectating also counts as "used a power" (no rewards). |
| 11 | Low | commands | The `weapon` command equips twice. "until spawn" does not clear an earlier "changed" gun. The Weapon power ignores the mode's weapon rules. |
| 12 | Low | client lifecycle | Connection lists grow for the whole session (DashView dropdowns, HudEntry, AdminTuning.watchBlasts, Powers.track). |
| 13 | Low | dashboard input | Gamepad: no way to open the panel and no navigation, and sliders can't be moved. On touch + mouse devices, toggles pick the half from the last mouse position. |
| i | Info | UI | A full copy of the dashboard UI goes to every client (`ReplicatedStorage.UITemplates.Drafts.AdminDashboardScreen_Import`). It is inert. |

**Security result.** I found no path for a non-admin to trigger a command or forge a power. See "Checked and OK" at the
end. The security-relevant findings are #2 (the admin reports themselves) and #3 (the exemption scope).

---

## 1. High: server-wide match tools outlive the admin; a paused Turf War round never ends

**Where**
- `MatchService.MatchMachine` `PauseClock` (:1166). The pause is dropped only by `_setPhase` to a non-live phase
  (:1527) or by `ResumeClock`.
- `BotService:SetFrozen` (:1527). The comment says "kept until switched off, across rounds".
- `RotationService:SetRoundsEnabled` (:851).
- Nothing calls `ResumeClock`, `SetFrozen(false)` or `SetRoundsEnabled(true)` except the commands. I grepped all of
  ServerScriptService for these calls.

**Failure scenario**
- An admin pauses the timer in a Turf War round and then leaves, crashes or forgets.
- `TurfWarMode.CheckEndCondition` always returns nil (`ServerScriptService.Server.Modes.TurfWarMode:216`).
- While paused, `_stepLive` returns before `_timeUp` (MatchMachine ~:1462), so the round never ends.
- Everyone left in the server is stuck in that round until it empties or another admin joins.
- The same applies to the other two switches:
  - **Rotation Off:** after the current round, every later player sits in the lobby on "Loading" forever, and SPAWN
    refuses.
  - **Freeze Bots:** bots stay frozen for every later round. Non-admin players farm free splats, coins and quest
    progress on standing bots. D6 only gates players who hold a power, so these rewards are not gated.

**Suggested fix (match + commands helpers)**
1. When the last admin leaves (Players.PlayerRemoving, if no other IsAdmin player remains), call
   `MatchService:ResumeClock()`, `BotService:SetFrozen(false)` and `RotationService:SetRoundsEnabled(true)`. This fits in
   PowerEffects or AdminService.
2. As a safety net, give each switch a cap, for example a MatchConfig `MaxPause` of 10 minutes that auto-resumes and
   logs. At least have `_stepLive` resume a pause older than the cap.
3. Optionally, gate rewards for bot splats while `BotsFrozen` is true.

## 2. Medium-High: long text from the dashboard breaks the DebugCommand schema and reports the admin

**Where**
- `AdminDashboardController.DashModel.resolve`: `$text` (:94–99) and the stored `$reason` (:100–104) insert the raw
  TextBox string as **one** wire argument.
- `DashView._bindText` (:660–689) sets no length limit.
- The server side: `SecurityService.DebugCommands.validateRequest` rejects any string arg over `MAX_STRING = 64` bytes
  (DebugCommands :39, :43, :61–64).
- The `\` bar avoids this because the Span Text arg is chunked by `ArgTypes.Text.Encode`. Kick, ban and announce
  messages are Span args (MaxLength 400).

**Failure scenario**
1. On Moderation, the admin types the Reason "Repeated slurs in chat and harassing several players after two warnings"
   (91 bytes), then Kick → Sure? → Kick.
2. `Net` drops the payload before AdminService ever sees it (Net :412–414, the `Schema` violation).
3. SecurityService reports `Net.Schema`:
   - severity Medium (weight 4);
   - class Plausibility (Hard = true);
   - against the **admin**.
4. The dashboard shows "No answer from the server" after the timeout, so the admin retries.
5. The reports add up:
   - 5 retries reach Watch;
   - about 13 reach Throttle, where every remote of the admin, weapon fire included, runs at half rate;
   - Ignore follows at 90 points.

   Enforcement is live-server only (`EnforceInStudio = false`), so this never shows in Studio playtests. The same
   happens with Match › Announce over 64 bytes.

**Suggested fix (DashModel)**
1. Resolve `$text` / `$<stored>` through the command's ArgType, as the bar does. Use the catalog entry's
   `Args[i].Type == "Text"` and `ArgTypes.Text.Encode(value, def, slotsLeft)`, which returns a list of chunks of at
   most 64 bytes for Span args.
2. Splice those chunks into `args` before the Confirm `true`.
3. For a non-Span text arg, refuse locally over 64 bytes ("Too long").
4. Optionally trim the TextBox to `MaxLength` characters.

## 3. Medium (security): Speed/Jump give a full movement anti-cheat exemption to any target

**Where**
- `AdminService.PowerEffects` `Apply` (:223–227) and `Respawned` (:244–248) call
  `MovementValidationService:SetExempt(id, true, "AdminSpeed"/"AdminJump")` whenever `value ~= nil`, i.e. any scale
  other than 1, including **0.5x speed**.
- `MovementValidator.SetExempt` (:628–651) turns off **all** movement checks for that combatant. That covers speed,
  flight and teleport (`IsExempt` = any reason).
- `speed`/`jump` accept any Players target, and the dashboard's Players page targets "all" by default
  (AdminDashboardConfig :131, :139).
- The power lives on the player for the whole server session.

**Failure scenario**
- An admin slows a suspected exploiter to 0.5x as a punishment, or sets "Movement Speed 1.25x" on Everyone for fun.
- Every targeted player is now exempt from Movement.Speed / Flight / Teleport for the rest of the session.
- An exploiter among them can teleport and fly with no reports and no corrections. The server never checks that the
  client actually applies the scale; the scale only reaches the client as the `AdminSpeed` attribute, which a modified
  client ignores.

**Suggested fix (commands + movement helpers)**
- Option A: exempt only `IsAdmin` players, and only for scale > 1.
- Option B (better): replace the exemption with scaled caps. For example, add a
  `MovementValidationService:SetSpeedScale(id, s)` that multiplies `AllowedSpeed` / rise caps by the server-side
  `Powers.Scale`, so non-admins stay validated.
- Either way, a slow-down (< 1) needs no exemption at all.

## 4. Medium: powers on non-admin players silently cancel their rewards for the session

**Where**
- `Powers.UsedThisRound` (:219–221) is true while **any** power is on. It is used by `ProgressionService`
  (`RewardPolicy.withoutAdmins`) and by `QuestService.adminRound`, which gates `deployedPlayer`, round end, leavers
  and `onGranted`.
- Powers are per player for the whole session.
- The `weapon` command forces "changed" (a session power) on every **lobby** target, even when the admin chose
  "spawn" (weapon.lua :56–60).

**Failure scenario**
- An admin turns on "Explosives?" or "Infinite Ink" on the Players page, whose target defaults to Everyone, or gives a
  gun to a lobby player.
- From then on, every targeted non-admin earns no XP, coins, stats, RecentMatches or quest progress in every round
  until someone switches the power off.
- They get no message saying why, and they can't clear it themselves (`unweapon` / `infink off` are admin commands).
- PLAN D6 reads "an admin who used a power earns nothing"; the code also punishes the targets.

**Suggested fix (match + commands helpers)**
- Make `isAdminRound` require `player:GetAttribute("IsAdmin") == true`, or decide explicitly that targets lose
  rewards.
- Also consider clearing non-admins' powers at MatchStarted, or telling the target ("An admin gave you Infinite Ink:
  no rewards this round").
- For a lobby target, `weapon` should arm until the next spawn only, unless the admin asked for "changed".

## 5. Low-Medium: one-click mass actions with the default target "all"

**Where.** In AdminDashboardConfig, the Players page Target defaults to `"all"` (:131). That page's Buttons rows are
plain buttons, not Confirm rows:
- Splat (`kill $target`, :143);
- Give Coins 100 / 1K / 10K (`give $target coins N`, :155–159);
- Respawn, Bring, Fly, Freeze and others.

**Failure scenario.** The admin opens the Players page meaning to act on one player and clicks "10K" before picking a
target. Up to 50 players receive 10,000 persistent coins in one click (`give` allows MaxTargets 50), with no undo.
"Splat" likewise splats every player and bot at once.

**Suggested fix.** Choose one:
- default the Players page target to "" (Pick a player), like Moderation;
- make the economy and splat buttons Confirm rows whenever the target is a group;
- send group-targeted economy actions only after a "Sure?" second click.

## 6. Low-Medium: Powers.Start shares a pcall with PowerEffects.Start

**Where.** `AdminService` `startPowers()` (:819–836) calls `PowerEffects.Start()` and then `Powers.Start()` inside one
pcall.

**Failure scenario**
- Any throw in `PowerEffects.Start()` skips `Powers.Start()`. Examples: a renamed signal, or a service that fails to
  require.
- With `started = false`, `Powers.tableFor` (Powers :101–119) scans `Players:GetPlayers()` with `GetAttribute` on
  **every** lookup for a non-owner id. Every bot id is a non-owner, as is every player id while unmapped.
- Those lookups run in hot paths: `CombatantStore.Tick` (per combatant, per frame, while the tank is below max),
  `TryConsumeInk`, every `PaintService:Paint`, every damage request and every projectile spawn.
- `PlayerRemoving → ForgetPlayer` is also never connected, so a leaver's powers survive a rejoin.
- The only symptom is one `[Admin] the admin powers did not start` warning.

**Suggested fix**
- Run `Powers.Start()` in its own pcall, after a separately pcall'd `PowerEffects.Start()`.
- In `tableFor`, skip the player scan when `owner` is empty and Start never ran (cache the result per frame), or start
  tracking lazily.

## 7. Low: answers that arrive while the panel is closed are lost

**Where**
- `DashView:Step` (:1101–1113) advances `self.T` and then returns while the panel is hidden, before `_stepToasts`.
- `DashView:Answer` → `Toast` (:769–783, :971–1035) stamps `At = self.T`.

**Failure scenario**
1. The admin clicks Kick → Sure? → Kick (or Shutdown or Ban) and presses `]` at once.
2. The queue keeps pumping, and the server answers "You can't kick an admin" or "Couldn't filter the message…".
3. On the next open, the toast is already past `Toast.Life + Out` and is destroyed unseen.
4. The row's red flash is lost too. Until then the toast frames sit hidden under Board.

**Suggested fix.** Choose one:
- show answers in the always-on surface (the bar's `showResult` toast) when the panel is closed;
- stamp toasts created while closed with the open time, so they show on the next open.

## 8. Low: a late reply after a timeout is credited to the next request

**Where.** `AdminController.onResult` (:469–482) matches a reply to `pending` by command **name** only. `:Run`
(:1138–1161) clears `pending` on its timeout with "No answer from the server".

**Failure scenario**
1. A slow command, such as `ban` (BanAsync on a live server), `give` or `resetdata` (DataStore), times out.
2. The row shows "No answer", and the admin presses again. The new request has the same name.
3. The first request's late reply is taken as the second one's answer.
4. The second one's real reply then falls through to the bar's toast.

Toggles can also show the wrong state for up to 1.5 s, because `SyncState`'s optimistic window is shorter than
queue + timeout.

**Suggested fix.** Remember the names whose timeout fired and ignore one late reply for each. Better: send a request
id in `Args` or a side field, and have AdminService echo it in `Data`.

## 9. Low: Ban with no length picked shifts the reason into the duration slot

**Where.** AdminDashboardConfig :224–225. "Ban Length" only stores a value when picked; "1 day" is a `Placeholder`.
DashModel :100–104 leaves an empty stored value out. `ban` takes `player, duration (required), reason (Span)`.

**Failure scenario.** The admin types a reason and clicks Ban twice without opening Ban Length. The wire is
`{ "u:123", "<reason>", true }`, so the reason is parsed as a Duration. The refusal reads "Pick a duration (10m, 1h, 1d,
7d, 30d or forever)" even though the plate shows "1 day".

**Suggested fix.** Store a real default (`Stored.length = "1d"`, the Duration wire for 1 day) when the page is built,
or refuse locally with "Pick a ban length".

## 10. Low: the Spectate power outlives its target and counts as a power for rewards

**Where.** `Commands.spectate` (:38) sets `Powers` Spectate on the caller. Nothing clears it when the target leaves.

**Failure scenario**
- The watched player leaves. The admin's `AdminSpectate` attribute stays set, so the client keeps
  `InkwaveAdminSpectate` bound (Idle, a lookup every 1 s).
- The dashboard's Spectate row shows the raw UserId (`tostring(v)`), and the admin has to turn it off by hand.
- Because Spectate is a power, `UsedThisRound` is true. An admin who only watched gets no rewards that round.

**Suggested fix**
- On PlayerRemoving, clear Spectate on every admin whose value is the leaver's UserId. This fits in PowerEffects.
- Exclude `Spectate` from `UsedThisRound`.

## 11. Low: weapon command double equip; "spawn" vs "changed"; mode rules

**Correction (2026-10-14, while fixing; see FIXES.md).** The double equip below did not really happen. Powers.Changed
is deferred in this place, so PowerEffects.Apply runs after the command's own Equip, and `equipWeapon(skipIfHeld)` then
finds the gun held. The other two points stand. All three are now fixed.

**Where.** `Commands.weapon` (:66–71) and `PowerEffects` (:228–231, :236–252).

**Failure scenarios**
- **Double equip:** `weapon me <gun> changed` on a living player calls `Powers.SetForPlayer`. Its `Changed` handler
  (PowerEffects.Apply) already equips the gun synchronously, and then the command calls `WeaponService:Equip` again.
  That is two equips in one frame (magazine reset, two WeaponChanged).
- **"spawn" doesn't clear "changed":** `weapon me <gun2>` (until spawn) on a player who holds a "changed" Weapon power
  leaves that power on. At the next spawn they get the old "changed" gun back, not their loadout.
- **Mode rules ignored:** `Respawned` re-equips the Weapon power in any mode, including Gun Game / Fixed weapon modes,
  while `unweapon` respects `ownLoadoutsAllowed`.

**Suggested fix**
- In the command, set the power last, or call Equip only when the power was not just set.
- Clear the power when "spawn" is chosen.
- Check `ownLoadoutsAllowed` (or the mode's `WeaponRules`) in `Respawned` before re-equipping.

## 12. Low: connection lists grow for the session

Destroying an instance disconnects its connections, but these tables keep the dead RBXScriptConnection objects:
- **DashView `_openList`** (:865–872) adds 2 connections per dropdown item to `self.Connections`. That is about 60 per
  open of the weapon list, and nothing ever prunes them.
- **HudEntry** re-injects on every HUD rebuild (:99–107, :143–152).
- **`AdminTuning.watchBlasts`** adds one per combatant record ever created (bots respawn as new records).
- **`Powers.track`** adds one per player join (:245).

**Suggested fix.** Keep per-list or per-injection connection tables and disconnect/clear them with the instance. In
Powers, key the per-player connection by player and drop it in ForgetPlayer.

## 13. Low: gamepad and touch input on the dashboard

**Gamepad**
- Opening is `]` or a click only (AdminDashboardController :331–341, HudEntry).
- No `GuiService.SelectedObject` or selection group is set on open, so a pad user can't reach the rows. Only B closes
  the panel.
- Sliders start a drag only on MouseButton1/Touch (DashView :461–465); there is no thumbstick or D-pad step.

**Touch + mouse devices.** A toggle's `Activated` picks the clicked half from `UserInputService:GetMouseLocation()`
whenever `MouseEnabled` is true (DashView :420–431). A finger tap on a touchscreen laptop uses the last *mouse*
position, so it can switch the wrong way.

**Suggested fix**
- Use the `InputObject` position (InputBegan on the switch) instead of the mouse location.
- Set `SelectedObject` to the first row on open when the last input was a gamepad.
- Map D-pad left/right to slider steps.

## i. Info: the dashboard UI reaches every client

`StarterGui.UI.Drafts.AdminDashboardScreen_Import` is replicated to all clients at runtime as
`ReplicatedStorage.UITemplates.Drafts.AdminDashboardScreen_Import` (seen in the running server).
- The live copy is correctly in `ServerStorage.AdminUi` and goes to IsAdmin players only.
- The draft is inert: the controller boots only for IsAdmin, and only on the exact name `AdminDashboardScreen`.
- `AdminDashboardConfig` (every command a row sends) is public in ReplicatedStorage anyway.

There is no capability leak, but D1's "nobody else has it" isn't literally true. Move the draft to ServerStorage if
that matters.

---

## Uncertain (not confirmed)

- **AdminSpectate `giveBack`** restores the `CameraType` it saw when it first took over. Scenario: spectating starts in
  the lobby (a Scriptable lobby camera), and the admin deploys before releasing. It would then restore Scriptable over
  the match camera. CameraController probably re-sets the type every frame, which would hide this; I didn't verify it.
- **Slider drag on phones:** `DashView:Step` also calls `_dragTo(UserInputService:GetMouseLocation().X)` every frame
  while dragging (:1119–1121). With two fingers down (thumbstick + slider), this may follow the wrong finger. Also,
  `InputEnded` of *any* touch ends the drag (:1586–1590). Needs a phone check.

## Checked and OK

**No forged command path**
- Every new command is an `AdminService.Commands` module, registered as `Admin.<Name>` via
  `SecurityService:RegisterDebugCommand`.
- `SecurityService` checks the schema, the rate limit (burst 10, 5/s) and the authoriser.
- `Dispatcher.run` refuses anyone who isn't an admin before parsing (:79–80).
- The Confirm flag is enforced server-side (:90–95).
- `ForgedRequests.spec` covers all 20 new or changed names.

**No new remotes.** AdminBlast reaches clients through a server-written record attribute. Powers and its signal are
server-only (a BindableEvent in a ServerScriptService module).

**Server hooks read the server store, not attributes**
- InfInk (CharacterService/CombatantStore, WeaponService), FireRate (WeaponService `adminFireScale`), OneShot
  (DamageModel via Adapter), BigInk (PaintService), Explosive (WeaponService), FastRespawn, InfSpecial, and the
  exemptions all use `Powers.*`.
- Client attributes (`AdminSpeed`, `AdminInfInk`, `AdminFireRate`, `AdminAutoAim`) only drive prediction and cosmetics.
  A client that sets them locally gets corrected by the server. AutoAim is client-only by nature.

**The dashboard reaches admins only**
- `AdminDashboardService` clones the GUI only for `IsAdmin == true`. That is a server-written Player attribute, which
  clients can't change server-side.
- The client boots only for IsAdmin, `AdminController:Run` refuses non-admins, and the DevBridge exists only in Studio.

**No-op promise holds**
- Every engine hook is one `Powers` lookup that returns the original value or spec unchanged without the power:
  - CombatantStore TryConsumeInk / AddInk / Tick;
  - WeaponService InfInk, `adminFireScale`, `explosiveRound` and Hitscan;
  - PaintService `bigInk`; DamageModel OneShot; `RespawnModel._fastFor`;
  - SpecialService `adminFill`; QuestService `adminRound`; RewardPolicy;
  - client AdminTuning, AdminScale and AimSolver.
- Bots and lobby players are covered.
- Combatant ids are never reused (`CombatantStore._nextId`), and the CombatantId attribute is cleared on removal, so a
  stale `Powers.owner` mapping can't hand an admin's powers to a bot.

**Lifecycle: OK**
- God, the exemptions and Weapon are re-applied on Respawned and on a new CombatantId (Powers re-fires `Changed`).
- MovementValidator exemptions die with the combatant's track.
- PowerEffects forgets bots on CombatantRemoving, and Powers forgets players on PlayerRemoving (when Start ran: see #6).
- AdminSpectate unbinds its render step when the attribute clears.
- The DashView blur is a single instance, set to 0 / disabled when closed.
- The paused clock is dropped on any end or abort, and `SetTimeRemaining` keeps the pause.

**Two admins at once.** Per-player powers, the explicit `on`/`off` sent by toggles and the one-shot `shutdown` guard
(`closing[effects]`) all behave. Each admin gets their own GUI.
