# GameplayHUDNew build: shared contract (2026-10-16)

The user approved the plan (`reference/gameplay_hud_new/PLAN.md`), all ★ recommendations plus their own decisions, and
asked to "make it live … import the stuff from figma into studio … open up multiple worktrees". The project is **not**
a git repository, so the parallel sessions share this folder and the **one** Roblox Studio (place "WIP",
placeId 116196356143708).

Published plan with videos: https://claude.ai/artifact/5j3bQ4dC7LZ4bxvDdBUcVR (read PLAN.md §3–§10; the preview code
in `reference/gameplay_hud_new/preview/src/hud.js` is the motion reference with exact timings).

## Who owns what (edit only your own files)

| Session | Owns (Studio scripts + specs) | Record |
|---|---|---|
| **lead** (coordinator) | Figma import; `MatchHud`, new `MatchHud.Screens.GameplayHUDNew`, `GameplayNew`, `HudKeycaps`, `QuestCompletedScreen` attributes, `ServerStorage.DevTools.HudV1Template`, the `StarterGui.UI.GameplayHUDScreen` template swap, `Tests.Hud.GameplayHUDNew.spec`, `Tests.Hud.GameplayNew.spec`, the full suite, playtests | `build/lead/CHANGES.md` |
| **server** | `ReplicatedStorage.Shared.Config.SpecialConfig`, `ServerScriptService.Server.Services.SpecialService`, `…Services.BombService`, `ReplicatedStorage.Shared.Config.SubWeaponConfig`, their specs | `build/server/CHANGES.md` |
| **input** | `ReplicatedStorage.Shared.Config.InputConfig`, `ReplicatedStorage.Shared.Input.KeyBinds`, `…Controllers.KeyBindsController`, `…Controllers.InputController`, `…MatchHud.KeyHints`, any new client flag-drop module, the InputCamera / CrossPlatform / UI.Layout specs | `build/input/CHANGES.md` |
| **crosshair** | `ReplicatedStorage.Shared.Config.CrosshairConfig`, `…MatchHud.Screens.CrosshairRig`, `Tests.Hud.CrosshairRig.spec` | `build/crosshair/CHANGES.md` |
| **callouts** (added 2026-10-16 evening) | `…MatchHud.Screens.HudCallouts`, `…MatchHud.Screens.DamageArcs`, `…MatchHud.Screens.CombatTextScreen`, their specs (`Tests.Hud.HudRedesignCallouts`, DamageArcs / CombatText cases) | `build/callouts/CHANGES.md` |
| **feedborder** | `…MatchHud.Screens.GameplayScreen` (and any new child module of it), the HudScreens / HudPolish / HudOverlays spec parts about the kill feed and the enemy-ink border | `build/feedborder/CHANGES.md` |

Studio checksums at the start (2026-10-16 ~16:00, `(h*31+byte) mod 2^32` over the whole Source):

| Script | Length / checksum |
|---|---|
| SpecialConfig | 6028 / 341857323 |
| SpecialService | 43096 / 786247868 |
| BombService | 27525 / 2205760720 |
| SubWeaponConfig | 6664 / 712225279 |
| InputConfig | 17246 / 516969458 |
| KeyBinds | 28731 / 222017565 |
| KeyBindsController | 14287 / 3892378412 |
| InputController | 29328 / 1318595711 |
| KeyHints | 4225 / 2870121665 |
| CrosshairConfig | 6859 / 2690684550 |
| CrosshairRig | 44326 / 3424276879 |
| GameplayScreen | 212107 / 1259179625 |
| GameplayNew | 50347 / 1130232151 |
| MatchHud | 119216 / 4294099285 |
| HudKeycaps | 21186 / 3092245589 |
| HudCallouts | 63968 / 161713358 |
| DamageArcs | 19827 / 1440824670 |
| CombatTextScreen | 58740 / 3258007675 |

## Studio rules (one Studio, five sessions)

- **Edit mode only.** Never start or stop a playtest; the lead runs playtests at the end. Check `get_studio_state`
  first; if Studio is in Play mode, wait (the user may be testing) and do read-only work meanwhile.
- **Pull before you edit, check before you push.** Keep exact local copies under your `build/<name>/` folder. Before
  pushing, re-read the script's checksum: if it differs from the one you pulled, someone else changed it: re-pull and
  merge, never overwrite.
- Push with `ScriptEditorService:UpdateSourceAsync` (or `multi_edit` for small edits) and verify the checksum after.
  For big sources serve your local file with `python3 -m http.server <port>` and `HttpService:GetAsync` it. Ports:
  server 8861, input 8862, crosshair 8863, feedborder 8864, lead 8865, callouts 8866 (check `lsof` first; stop your server when done).
- Compile-check before pushing (`loadstring` the source in execute_luau). Strict Luau: watch the 200-locals limit.
- In Edit mode, require modules through `ServerStorage.DevTools.FreshRequire`. Run **only your filtered specs**
  (`F.new():Require(game.ServerStorage.DevTools.TestRunner).RunDetailed({ Filter = "…" })`) inside `task.spawn`,
  writing the summary to an attribute; never the full suite (the lead runs it).
- Never leave a ChangeHistory recording open (one stuck recording blocks every MCP session).
- Every gameplay change gets a rollback switch (an attribute or config value) and a line in your CHANGES.md:
  before / after checksums, what changed, how to roll back, which specs ran and their result.
- Security: `Tests/Damage/NoClientDamage` and RemoteFuzz rules stand. **No new remote is needed** for this build.
- No git: don't commit, branch or stash. Don't edit files you don't own; if you need a change in someone else's
  file, message that session (ListAgents → SendMessage) with the exact change, or note it in your final report.

## Done means

Your files pushed and checksum-verified, your filtered specs green (or each failure explained), `CHANGES.md` written,
and a short final report: what's live, new checksums, any change you need from another session.

## The new live template (lead builds it; 2026-10-16 evening)

`StarterGui.UI.GameplayHUDScreen` keeps its name. Until the swap the new one is `StarterGui.UI.Drafts.GameplayHUDScreen_HUDNew`
(attributes `Layout = "GameplayHUDNew"`, `Version = "GameplayHUDNewV1"`, `Redesign = true`, `TeamColors = true`). Parts the
other sessions read, under `Screen` (1080p design px, centre positions):

| Part | What it is |
|---|---|
| `Countdown` (Frame 175 x 175 at 945.5, 223.5) | `Number` (TextLabel "10", FredokaOne, white, 8 px dark stroke) + `Ring` (ImageLabel: WHITE art, `ImageColor3` #D8FFCA = Figma's pale green). HudCallouts tints the ring red #ff4b4b while it counts (the clock's red). |
| `Callout` (Frame 666 x 91 at 957, 356.5) | `Team` (TextLabel, UIGradient, right-aligned: the team word in its ink) + `Rest` (TextLabel, white, left-aligned). No `Label` child. |
| `SpecialPrompt` | the live notification pill, moved under the call-out (centre y about 420) |
| `IncomingShot` (Frame) | `Indicator` (ImageLabel): the Figma pink jelly arc 970:3061, drawn for the top of the ring, tip outward, **as drawn (not tinted)**. No `Shine` child. |
| `KillBanner`, `KillFeed`, `Crosshair`, `Minimap`, `EnemyInkBorder`, `EnemyHealthbar`, `ToastSlot`, `Actions`, `ModeLabel` | kept from the live template (KillFeed moved to start at about (1508, 176)) |
| new: `AllyPoints`, `EnemyPoints`, `Top`, `Leading`, `CoinFeed`, `Player`, `GunSlots` (+ `WeaponName` inside), `Abilities`, `KeyBar`, `Version` | drawn by `Screens.GameplayHUDNew` (lead) |
| gone | `Controls` (Emote / Settings / Slide / Inspect / Lobby rows: the keys keep working, D14) |
