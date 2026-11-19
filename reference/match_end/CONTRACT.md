# Match end build: contract (2026-10-09)

The interfaces between the build streams. [PLAN.md](PLAN.md) says what the player sees and why; this file says who
writes what and how the pieces call each other. Helpers follow [AGENT_RULES.md](AGENT_RULES.md).

The three screens were imported today and sit in `StarterGui.UI.Drafts`:

| Part | ScreenGui (keep these names) | Import notes |
|---|---|---|
| 1 MVP | `MVPWinnerScreen` | reference/mvpwinner_export/README.md |
| 2 bars | `JudgingMeterScreen` | reference/judging_meter_export/README.md |
| 3 top 5 | `Top5PlayersScreen` | reference/top5players_export/README.md |

The live `JudgingScreen` (Group 314) stays: it keeps drawing the TIME'S UP! / FINISH! callout during MatchPhase Ended,
and the whole old round end when `MatchEndConfig.Enabled = false`.

---

## 1. Who owns what

Edit only your own scripts. Anything else you need goes in your report.

| Area | Owner | Scripts and instances |
|---|---|---|
| A data | helper A | `ReplicatedStorage.Shared.Modes.MatchScore` (new), `ReplicatedStorage.Shared.Modes.Accolades` (new), `ServerScriptService.Server.Services.MatchService.MatchMachine` (edit), `ReplicatedStorage.Shared.Types.Match` (edit: §2 types), `ReplicatedStorage.Shared.Config.RotationConfig` (`ResultsDuration` only), `ReplicatedStorage.Shared.Config.MatchConfig` (the Results phase length only); specs in `ServerStorage.Tests.MatchEnd` (MatchScore, Accolades, Showcase) and fixes to existing specs that pin medals, row shapes or those durations |
| B bars | helper B | `StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.JudgingMeterScreen` (new binder); additive helpers in `UIController.ViewModels.JudgeModel` if you need them; template additions in `StarterGui.UI.Drafts.JudgingMeterScreen`; specs in `Tests.MatchEnd` |
| C stage | helper C | `UIController.MatchHud.MatchEndShow` (new), `UIController.MatchHud.Models.Lineup` (new, pure), `StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController` (additive: `SetLiveHidden`), the `Showcase` marker folders in `ServerStorage.Maps.<MapId>`; specs in `Tests.MatchEnd` |
| D screens | helper D | `UIController.MatchHud.Screens.MvpWinnerScreen` (new), `UIController.MatchHud.Screens.Top5PlayersScreen` (new); template additions in `StarterGui.UI.Drafts.MVPWinnerScreen` and `StarterGui.UI.Drafts.Top5PlayersScreen`; specs in `Tests.MatchEnd` |
| lead | this session | `ReplicatedStorage.Shared.Config.MatchEndConfig` (structure; helpers tune only their section's values), `MatchHud.Models.ResultsTimeline`, `MatchHud.RoundEnd`, `MatchHud` (main), `MatchHud.Preview`, `UIController` (DevBridge), `ReplicatedStorage.Shared.Types.Keys`, `UiScreens.ScreenPolicy`, `AudioConfig`, `AudioController.MusicDirector`, moving the three screens live, the screen-count specs |

`MatchEndConfig` source: `reference/match_end/code/lead/MatchEndConfig.lua` (the lead pushes it first).

---

## 2. Data: `MatchResults.Showcase` (helper A writes it, everyone reads it)

Added to `ReplicatedStorage.Shared.Types.Match`:

```lua
export type ShowcaseEntry = {
	CombatantId: number,
	TeamId: number,
	Rank: number, -- 1 = best
	Score: number, -- the match score (MatchScore), whole, >= 0
	Kills: number,
	Deaths: number,
	Assists: number,
	Captures: number, -- flags captured (Capture the Flag), else 0
	Returns: number, -- flags returned (Capture the Flag), else 0
	Headshots: number,
	Dominations: number,
	BestStreak: number, -- the longest run of splats without being splatted
	WeaponId: string?, -- the main weapon (most splats, primaries before the grenade); nil = the puppet's default
	Skin: string?, -- that weapon's skin id; nil = the default
	Awards: { string }, -- Accolades ids, best first, 1..MaxPerPlayer (never empty: "Top5" is the fallback)
	AwardValues: { number }, -- the number each award's reason shows, same order as Awards
	DisplayName: string?,
	AvatarUserId: number?,
}

export type ShowcaseTeam = {
	TeamId: number,
	Kills: number,
	Assists: number,
	Deaths: number,
	Captures: number,
}

export type Showcase = {
	Version: number, -- 1
	Mvp: number?, -- CombatantId of rank 1 when their Score > 0; nil = no MVP part
	Top: { ShowcaseEntry }, -- ranks 1..min(TopCount, eligible), rank order; may be empty
	Teams: { ShowcaseTeam }, -- team totals, TeamId order; empty in free-for-all
}

-- MatchResults gains:  Showcase: Showcase?
```

- Built in `MatchMachine._finishRows` (after the mode's results, beside DisplayName / Headshots), so every client
  sees the same thing. Arrays only, no id-keyed maps (remote serialisation).
- Eligible: every row without `Left = true`, both teams, bots included (D2).
- The "MVP" medal moves to `Showcase.Mvp` (removed from any other row; nothing added when `Mvp` is nil).
- `KillBonus` gains `Best` (max `Streak` reached). Flags: `ModeData.Players[i].Captures` / `.Returns` when present.
- The client reads `store.Results.Showcase` (Bindings stores the whole payload). Results without it (an older
  server) make the lead fall back to the old round end.

---

## 3. `Shared.Modes.MatchScore` (helper A; pure)

```lua
export type Stats = { Kills: number?, Assists: number?, Deaths: number?, Captures: number? }
export type Ranked = { CombatantId: number, Kills: number, Deaths: number, Assists: number, Captures: number,
	Left: boolean?, Score: number? }

MatchScore.score(stats: Stats, weights: { Kill: number, Assist: number, Capture: number, Death: number, Floor: number }?) -> number
	-- whole number >= Floor; weights default to MatchEndConfig.Score
MatchScore.better(a: Ranked, b: Ranked) -> boolean
	-- higher Score, then more kills, fewer deaths, more assists, more captures, lower CombatantId
MatchScore.rank(rows: { Ranked }, weights?) -> { Ranked }
	-- a sorted copy with Score filled in; rows with Left = true are dropped
```

## 4. `Shared.Modes.Accolades` (helper A; pure)

```lua
export type AwardStats = { Kills: number, Deaths: number, Assists: number, Captures: number, Returns: number,
	Headshots: number, Dominations: number, BestStreak: number, Score: number, IsMvp: boolean,
	ClassKills: { [string]: number }? } -- splats per weapon class ("Sniper", "Shotgun", "Rocket", …)

Accolades.List -- the award table (PLAN.md §7.1), data: { Id, Title, Reason ("Got %d kills!"), … }
Accolades.pick(stats: AwardStats, max: number?) -> ({ string }, { number })
	-- ids best first and the value each reason shows; at least { "Top5" }
Accolades.describe(id: string, value: number) -> (string, string)
	-- title, reason ("Mercenary", "Got 14 kills!"); unknown id -> ("", "")
```

Clients only call `Accolades.describe(entry.Awards[i], entry.AwardValues[i])`.

---

## 5. `Shared.Config.MatchEndConfig` (lead)

The source is `code/lead/MatchEndConfig.lua`. Keys used across streams:
- `Enabled`, `Board`, `Wipe`, `Timeline` (lead);
- `Score`, `TopCount`, `Awards` (A);
- `Judge.Units[modeId]`, `Judge.Backdrop` (B);
- `Mvp` (beats, `Area`), `Top5` (beats, `FeetGap`) (D);
- `Stage`, `Lineup` (C).

---

## 6. The one clock (lead)

T = seconds since the rotation's Results phase began on this client (the round end's existing clock). Each part
has a local clock that is 0 when its wipe starts to open. Part lengths (`MatchEndConfig.Timeline`, wipe start to
the next wipe start): MVP 5.25, judge 5.55, line-up 6.7 = 17.5 (`RotationConfig.ResultsDuration`).

| T (all parts present) | What the lead does |
|---|---|
| 0 | `show:SetMap(map)`; `show:PrepareMvp(entry, color)`; `mvp:Prepare(...)`; wipe 1 starts (covers the TIME'S UP! stamp) |
| 0.3 covered | `show:Enter("Mvp")`; MVPWinnerScreen shown (everything at rest-hidden) |
| 0.45 | wipe 1 opens; m = T − 0.45: `show:Step("Mvp", m, dt, reduced)`, `mvp:Render(m, reduced)` every frame |
| 5.25 | wipe 2 starts |
| 5.55 covered | `show:Enter("Judge")`; MVPWinnerScreen hidden; JudgingMeterScreen shown; Top5PlayersScreen enabled at alpha 0 (so its layout is computed); `show:PrepareLineup(entries, colors)` |
| 5.7 | wipe 2 opens; j = T − 5.7: `meter:Render(j, JudgeModel.sample(j, data, 1, timing), reduced)` |
| 10.8 | wipe 3 starts |
| 11.1 covered | `show:Enter("Lineup", { CardPoints = top5:GetCardPoints(), Viewport = viewport })`; meter hidden |
| 11.25 | wipe 3 opens; l = T − 11.25: `show:Step("Lineup", l, dt, reduced)`, `top5:Render(l, reduced, xp)` |
| 17.5 | the vote opens: `show:Leave()`, every show screen hidden |

- No MVP (`Showcase.Mvp == nil`): part 1 is skipped (the judge starts at T 0). No two teams: part 2 is skipped.
- Interrupted (LOBBY, the vote, the HUD hidden, a new round): `show:Leave()` and every screen `:Reset()`.
- The wipes run on this clock (`Manual = true`, `StepAt`), so previews at a fixed T are exact.

---

## 7. Screen binders (B, D)

Common rules (the ResultsScreen pattern):
- built once on the UiScreens clone of the screen (`gui`); never clone template parts after bind;
- these screens show with no UiScreens transition: the binder writes every transparency itself (capture each
  part's authored transparencies at bind time; alpha 0..1 on top);
- `Render` is pure in time: rendering the same time twice gives the same look (previews freeze at a T);
- texts are Frame { Shadow, Text } pairs: set both;
- `Reset()` hides everything (alpha 0) and stops nothing else; `Inspect()` returns a table for the DevBridge;
- team inks: white art is painted with `ImageColor3`; pill text uses `JudgeScreen.textOn(color)` for contrast.

### 7.1 `MatchHud.Screens.JudgingMeterScreen` (B)

```lua
JudgingMeterScreen.new(gui: ScreenGui) -> JudgingMeterScreen
:Prepare(data: JudgeModel.JudgeData, info: {
	Unit: string?, -- MatchEndConfig.Judge.Units[modeId]; nil = none
	ColorA: Color3, ColorB: Color3, -- left = the viewer's team (data.TeamA)
	TotalsA: ShowcaseTeam?, TotalsB: ShowcaseTeam?, -- optional totals strip
})
:Render(j: number, frame: JudgeModel.JudgeFrame, reduced: boolean)
	-- j = the judge clock; frame = JudgeModel.sample(j, data, 1, timing) (the lead passes ResultsTimeline.judgeTiming())
:Reset()  :Inspect()  :Destroy()
```

Look: the title "Judging" with Dot1-3 bobbing (`frame.Dots`); the bar and pills enter with `frame.BarIn`; the two
fills (`Meter.LeftMeter` / `RightMeter`: Fill width + Marker at the fill's end) follow `frame.BarA` / `BarB` with
`frame.Jitter`; the numbers are `frame.TextA` / `TextB` ("??" while hidden); on the hit the title becomes
`frame.StampText` ("<TEAM> WINS!" / "IT'S A TIE!") with `frame.StampPop`, the loser's number and pill dim with
`frame.Dim`; fills, markers and pills take the team inks. A dim backdrop (`Judge.Backdrop`) sits behind it.

### 7.2 `MatchHud.Screens.MvpWinnerScreen` (D)

```lua
MvpWinnerScreen.new(gui: ScreenGui) -> MvpWinnerScreen
:Prepare(info: { Name: string, Score: number, Color: Color3? }) -- Title "MVP: <Name>", Score "Score: <n>"
:Render(m: number, reduced: boolean) -- MatchEndConfig.Mvp beats; m = 0 when the wipe opens
:Reset()  :Inspect()  :Destroy()
```

### 7.3 `MatchHud.Screens.Top5PlayersScreen` (D)

```lua
Top5PlayersScreen.new(gui: ScreenGui, onLobby: (() -> ())?) -> Top5PlayersScreen
:Prepare(info: {
	Entries: { ShowcaseEntry }, -- rank order, 0..5
	NameOf: (combatantId: number) -> string,
	LocalId: number?, -- the viewer's CombatantId (YOU)
	Colors: { [number]: Color3 }, -- TeamId -> ink
})
:GetCardPoints() -> { Vector2 }
	-- per rank 1..#Entries: where that player's feet go, in GUI coordinates (AbsolutePosition space):
	-- the top centre of PlaceN's name block, FeetGap design px above it
:Render(l: number, reduced: boolean, xp: { Xp: number?, Coins: number?, LeveledUp: boolean? }?)
:GetButtons() -> { GuiButton } -- { LobbyBtn } when the template has one
:Reset()  :Inspect()  :Destroy()
```

Template additions D makes (all anchored 0.5, 0.5, editable, documented):
- `PlaceN.Award`: Frame { Shadow, Text } in PlayerName's style, smaller, above PlayerName: the award title + reason;
- `Screen.LobbyBtn`: the old ResultsScreen's LOBBY art and label (D7);
- `Screen.XpStrip`: Frame { Shadow, Text } "+120 XP  +40 COINS" (D3), counting up.

Unused places (fewer than 5 players) hide. The rows show Score / Kills / Assists / Deaths from the entry.

---

## 8. `MatchHud.MatchEndShow` and `MatchHud.Models.Lineup` (C)

```lua
MatchEndShow.new(options: {
	Visuals: any, -- CharacterVisualController (CreateDisplayPuppet, SetLiveHidden)
	Camera: any, -- CameraController (SetMode, GetMode)
	Lighting: Lighting?, Workspace: Workspace?, -- injectable for specs
}) -> MatchEndShow
:SetMap(map: Model?) -- the round's map in the Workspace; nil = find it
:PrepareMvp(entry: ShowcaseEntry, color: Color3)
:PrepareLineup(entries: { ShowcaseEntry }, colors: { [number]: Color3 }) -- builds hidden, at most one puppet per Step
:IsReady(kind: "Mvp" | "Lineup") -> boolean
:Enter(kind: "Mvp" | "Judge" | "Lineup", args: { CardPoints: { Vector2 }?, Viewport: Vector2? }?)
	-- called under a full cover. Mvp / Lineup: camera Scripted (instant), live puppets hidden (SetLiveHidden),
	-- depth of field on (Mvp), that stage's puppets shown and placed. Judge: camera "Overview", live puppets
	-- shown, no depth of field, stage puppets hidden.
:Step(kind, t: number, dt: number, reduced: boolean) -- writes the camera for the part's local clock
:Leave() -- camera mode and CFrame back, live puppets shown, lighting restored exactly, every puppet destroyed;
	-- safe to call twice and when nothing was entered
:Inspect() -> { [string]: any }
```

- Stage spots: `map.Showcase.MvpSpot` / `MvpCamera` / `LineupSpot` / `LineupCamera` (invisible parts); without
  them, the MVP's team spawn pad (PLAN.md §5).
- Line-up placement: each card point is turned into a ray from the line-up camera's final pose and dropped on the
  stage's floor plane, so every player stands right above their card (rank 1 nearest). `Models/Lineup` holds that
  math pure (camera pose + FOV + viewport + points → feet CFrames), with a spec.
- `CharacterVisualController:SetLiveHidden(hidden: boolean)`: hides / shows every live puppet (players and bots,
  the local one too) on this client only; display puppets are unaffected. Additive.

---

## 9. What the lead does with the pieces

`MatchHud.RoundEnd` gains the three parts on `ResultsTimeline` (§6), drives the wipes, the cues and the screens'
`Render`, and owns one `MatchEndShow`. `MatchHud.wanted` shows `MVPWinnerScreen` / `JudgingMeterScreen` /
`Top5PlayersScreen` from RoundEnd's wants. The three screens join `Keys.UiScreens`, `ScreenPolicy` (Results layer,
Orders 3-5) and `ROUND_END_SCREENS`, and move from Drafts to `StarterGui.UI` at the end (screen counts 14 → 17).
