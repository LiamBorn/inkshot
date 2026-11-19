# Weekly quests: client helper notes (2026-10-10)

Built in WIP (Edit mode only, no playtest started) against [CONTRACT.md](CONTRACT.md) §2, §4, §6 and §7.
Before / after copies: `code/client/before/`, `code/client/after/`, unified diffs `code/client/*.patch`.
The pushed sources are also in `code/new/cli_*.lua` (served by the bridge on 8841).

## Read first: where I left the contract

1. **LobbyController itself got one small edit** (not in my §7 list). ProfileAdapter can hold the quest coins off
   the counter, but nothing redraws the counter when the hold ends: LobbyController only refreshes on a profile
   sync. So `LobbyController:Start()` now connects `ProfileAdapter.HoldChanged` to
   `ProfileAdapter.applyHold(synced); rebuildData(); refreshScreens()`. It's 10 lines inside `Start`. **No new
   top-level local** (still 199, counted).
2. **A shared hub: `Controllers.QuestController.QuestEvents`** (a child of my unit, with no controller requires).
   - MatchHud doesn't route the `QuestComplete` Notify to HudCallouts, and MatchHud isn't mine. Also, the call-out
     has to follow the eruption, which can start late (after a respawn) and counts up as the coins land.
   - So `FXController.QuestBurst` fires `Started / Counted / Finished` and HudCallouts listens.
   - The lobby counter's hold also lives there: `hold / release / shownCoins / HoldChanged`.
   - HudCallouts, ProfileAdapter and QuestBurst each find QuestEvents with a guarded lookup
     (`FindFirstChild` + `pcall(require)`). If it's missing, they keep working without the quest parts.
3. **The hold never makes the counter dip.** The counter shows `max(min(raw, coins before the payment), raw −
   held)`, so it can't fall below the number it showed before the quest paid.
   - If the paid profile view arrives *before* the Notify, the counter has already moved and nothing is held. The
     server sends the Notify right after its Update, and the sync is batched to the next frame, so in practice the
     Notify comes first.
   - The hold lowers `LobbyData.Coins` itself, which the shop also uses to decide what you can afford. For up to
     6 s after a quest pays, the shop sees the old balance.
4. **The quest row's count label is widened at bind time** (0.92 of the bar, centred). The imported box only fit
   "5/20", and live values look like "4,350/12,000". The `BaseSize` attribute is updated too, so UiScale keeps the
   new box.
5. **The pour back starts at 1.8 s, not 1.6 s.** In the Edit-mode run, the last wave's coins land at about 1.8 s
   (`QuestBurst.Timing.PourAt`).
6. **Someone else's eruption is skipped** while I'm not deployed (in the lobby I can't see their character), during
   the round-end show, beyond `ViewDistance`, or when their character doesn't show within 6 s.
7. **Non-coin rewards** (none are paid today) erupt with the coin art too. The panel hides the coin icon for
   them and labels them "N Gems" / "N XP" / "Chest".
8. **Your Edit camera has moved.** One preview setup moved `workspace.CurrentCamera` to (0, 507, 22), looking down
   at y = 505, before `screen_capture` turned out to be unavailable. I didn't save the old position, so I couldn't
   put it back.
9. **No FXConfig change.** QuestBurst keeps its own timings in `QuestBurst.Timing`. The numbers from the contract
   are read from `QuestConfig.Burst`.

## What was built

### A. `Controllers.QuestController` (new unit) + `QuestPanel`, `QuestEvents`

- **Data and binding**
  - It listens to `PlayerDataSync` in `Init` and reads `payload.Quests` (the shape in Types.Player v6, already
    live). No `Quests` in the view means "no quests".
  - It binds `LeaderboardQuestsScreen` (`Keys.UiScreens`) through `UiScreens:Get` at Start, `UiScreens.Bound`
    and `UiScreens.Ready`. If the screen never comes, it never errors.
- **The panel (`QuestPanel`)**
  - Subtitle "New quests every week".
  - Timer "<timeLeftText>\nTill reset", from `ResetsAt` against `workspace:GetServerTimeNow()`. If `ResetsAt` is
    0 or missing, it uses this week's reset. It updates once a second while the screen shows.
  - Rows `Quest1..3`: the description (Shadow and Text), the count with commas, the reward ("1,000 Coins") and
    the coin by reward kind.
  - The Fill width is the fraction, keeping the bar's left edge (the Fill is anchored 0.5, 0.5).
- **Motion**
  - A spring with a slight overshoot moves the bar. A change while the panel is closed shows when it opens.
  - A row whose progress moved pulses once (a `QuestPulse` UIScale).
  - When the week turns, the rows flip in one after another and fill from empty.
- **Done look, built in code**
  - The bar goes full and lime, the count reads "Done!" and a lime check stamp (`QuestDone`: two rounded arms,
    tilted) sits over the coin.
  - The band is dimmed, and the coin, sunburst and reward text are greyed.
  - A designer `Done` child is used instead when a row has one.
  - **Only colours, Size and Visible are written, never transparency**, so the screen's fades can't undo it.
    Everything is built and given its starting look at bind time, before any fade records it.
- **Hiding**
  - With fewer than 3 slots, the unused rows hide.
  - With `Enabled = false`, `Panel.Visible = false`.
- **Public API**
  - `:GetQuests()`, `:GetPanel()`, `:Inspect()` and `:SetQuests(view)`.
  - Studio-only `QuestController.DevBridge`: `"State"`, `"Inject" <Quests view>`, `"Clear"`.

### B. `FXController.QuestBurst` (new) + the FXController hook

- **FXController hook**
  - The Notify `QuestComplete` goes to `questBurst:Notify(payload)`.
  - The burst steps in `onHeartbeat`.
  - Public method `FXController:QuestBurst(data)`.
  - Studio DevBridge `"QuestBurst"`: `{ Amount, Owner?, Text?, Position? (Vector3 | "Camera"), CombatantId? }`,
    plus `"State"` and `"Clear"`.
  - Two new top-level locals: FXController goes from 195 to 197.
- **The eruption**
  - Pieces come from `QuestConfig.Burst`: 250 → 25, 500 → 50, 1000 → 60. They leave in 3 waves 0.15 s apart, each
    launched as a splat's bonus coin.
  - Each wave is its **own CoinDrop instance**: per burst 3 drops of ≤ 20 pieces each. The splat coins' CoinDrop
    and its caps (24 per spawn, 96 live) are never touched; the spec checks this.
  - The pop is a `CoinBurst` sparkle ×1.6, a gold ink ring at the feet (`ProjectileRenderer:PlayInkRing`) and
    the CoinPickup cue pitched to 1.3.
  - The pickups use the existing `onCoinCollected`; landings use `onCoinLanded`. All particles go through
    `playRecipe` and the particle slots. No new textures: the coins are CoinDrop billboards.
- **Owner vs others**
  - The owner's pickup ticks are throttled to 12 per second, with the pitch chain rising. Others' bursts get no
    ticks, and the pop sound is positional.
- **Queue**
  - Mine: deployed and alive plays now; splatted waits for the respawn; MatchPhase Ended / Results or a round-end
    screen showing waits.
  - In the lobby, mine plays from `Workspace.InkLobbyStage.PedestalTop` + 3.2 when
    `LobbyController:GetScreen() == LobbyScreen`, the bundle card and showroom HUD aren't showing, and the
    pedestal is near the camera. The coins hover there (no ground).
  - Per player: smallest first, `Gap` 1.2 s start to start. `MaxConcurrent` 2, mine first. Arrivals settle for
    0.1 s so two quests from one splat sort by size. The queue holds at most 8; someone else's oldest is dropped
    first.
- **The hold**: my Notify calls `QuestEvents.hold(key, amount, 6)`. The hold is released when the burst finishes
  (its last coin lands) or is cleared.

### C. `MatchHud.Screens.HudCallouts`

- **Labels built in code under `Screen.Callout`**
  - `QuestText`: the quest text under the pill, white.
  - `QuestReward`: a gold "+500 Coins" tag on the pill's top-right corner, tilted −6°.
  - Both are hidden until used and have `BaseThickness` strokes, so UiScale scales them.
- **Timing**
  - It starts on `QuestEvents.Started` (lobby eruptions are ignored, since there's no HUD there).
  - It counts on `Counted` and holds until `Finished` + 0.7 s: at least `QuestHold` (2.6 s after the slide in),
    at most 5.5 s.
- **Sharing the slot**
  - It takes the call-out slot like "1 Minute Left!", and the kill banner waits behind it.
  - A time call-out cuts in, and the quest call-out comes back afterwards. Several queue. `Reset` clears them.
  - A screen without the call-out shows "QUEST COMPLETE! +500 Coins" in the notification pill instead.
- **API**: `:QuestComplete(info, now)`, `:QuestCount(key, n, now)`, `:QuestDone(key, now)`,
  `HudCallouts.questRewardText`, and `Inspect().Quest / QuestQueue`.

### D. `LobbyController.ProfileAdapter` (+ the LobbyController wiring above)

- `fromView` records the view's coins (`QuestEvents.noteCoins`) and returns `Coins` = what the counter shows.
  `RawCoins` is the view's own number, and `HeldCoins` is what is held back.
- `ProfileAdapter.applyHold(data)`.
- `ProfileAdapter.HoldChanged` (= `QuestEvents.HoldChanged`).
- The hold ends when the eruption lands, or after 6 s at most. The LobbyScreen counter then counts up (its own
  tween runs while it shows).

## Scripts (checksum `(h*31+byte) mod 2^32`)

| Script | Old | New |
|---|---|---|
| `Client.Controllers.QuestController` | new | **4078719856** |
| `QuestController.QuestPanel` | new | **4046113721** |
| `QuestController.QuestEvents` | new | **973761430** |
| `Client.Controllers.FXController.QuestBurst` | new | **2183742987** |
| `Client.Controllers.FXController` | 2487433968 | **3855807858** |
| `UIController.MatchHud.Screens.HudCallouts` | 3802280771 | **1789713235** |
| `LobbyController.ProfileAdapter` | 125508214 | **4189807695** |
| `Client.Controllers.LobbyController` (wiring only, see above) | 2654213998 | **1153712393** |
| `ServerStorage.Tests.Quests["QuestPanel.spec"]` | new | **3748589286** |
| `ServerStorage.Tests.Quests["QuestBurst.spec"]` | new | **3440054223** |

FXConfig is unchanged (3768022935).

## Specs

**My specs: 22/22 pass.**
- **`Quests/QuestPanel.spec`, 9/9.** It runs on a non-Archivable, script-free copy of the live
  `StarterGui.UI.LeaderboardQuestsScreen`.
  - It covers: the helpers (counts, rewards, fraction, timer text), the 3 rows and subtitle, no quests (rows
    hidden, countdown runs), bad data, filling (texts, commas, reward, fill width and left edge, the widened count
    box), the done look (it comes off again on a new week; no transparency writes), hidden rows and
    `Enabled = false`, the countdown ticking only while visible, the spring with overshoot, the pulse, the week
    flip, and QuestController without a screen.
- **`Quests/QuestBurst.spec`, 13/13.** It runs on detached instances with a fake clock.
  - The helpers: 250 / 500 / 1000 → 25 / 50 / 60, and waves of at most 24.
  - One burst: 60 pieces (past a splat drop's 24) rain within 12 studs and are all poured back, none early. The
    splat CoinDrop's state is untouched.
  - Ticks are at most 12 per second with the chain rising, and there are none for others.
  - Only billboard art is used: no ParticleEmitter, only the CoinDrop images.
  - The queue: splatted / show / lobby puppet (hovering, no floor lookup); smallest first, Gap, MaxConcurrent and
    mine first; 2 concurrent bursts reach 120 live coins (above CoinDrop's MaxLive 96) with nothing forced in
    early; someone else's skips (view distance, lobby, OtherWait, no CombatantId).
  - The Notify: the hold and its release, dedupe, and no hold for others.
  - The ProfileAdapter hold maths: Notify first, sync first, two quests, expiry, no holds.
  - The HUD call-out: lobby ignored, banner yields, counting, Done, leaving; a time call-out cutting in, the
    queue, Reset.

**Areas I touched:**
- **`Quests/` (whole folder, including the lead's and server helper's): 74 passed, 0 failed, 1 skipped.**
- **`AudioFX/`: 163 passed, 0 failed, 1 skipped.**
- **`Hud/`: 197 passed, 0 failed, 3 skipped.**
- **`Core/Contracts`: 10/10.** Every controller's `Name` matches, QuestController included.
- **`Lobby/`: 162 passed, 3 failed.** All 3 failures are tween-timing specs: `LobbyDrips` ("droplets at rest")
  and `LobbySpawnShine` (2 tests). My tween probe (a 0.3 s TweenService tween) was still at 0 after 0.5 s, so
  Studio wasn't drawing. Per the rules I'm counting these as timing skips. ProfileAdapter's own specs
  (`Lobby/LoadoutData`) pass.
- **`UIKit/`** (I didn't touch it; I ran it only to check the screen registry): 113 passed, 3 failed, 1 skipped.
  The 3 failures are the same timing kind (`UiFx` drips and hover, `UiFxOoze`).

## Previews

- **`screen_capture` timed out every time** (4 tries, with and without a camera pose). Studio was focused in Edit
  but not drawing; the tween probe was frozen too. There are **no capture files**.
- **Panel** (a non-Archivable ScreenGui `StarterGui.QuestPanelPreview`, removed afterwards): bound with one done,
  one 7/25 and one 4,350/12,000 quest.
  - The layout resolved at 1919 × 1080: rows 300 × 90 px, the check stamp 56 px square over the 66 px coin, the
    count box 166 px across the 180 px bar.
  - The texts read "Done!", "7/25", "4,350/12,000", "1,000 Coins" and "1D 05H 57M\nTill reset".
- **Burst** (a non-Archivable folder `Workspace.QuestBurstPreview` at y = 500, removed afterwards): a 500-coin
  burst on a fixed 1/60 s step.

  | Time | Coins | Highest coin | Mean / max distance | Gold splats | Collected |
  |---|---|---|---|---|---|
  | 0.75 s | 50 | 11.4 studs | — | 0 | 0 |
  | 1.5 s | 50 | — | 5.8 / 7.6 studs | 33 | 0 |
  | 2.1 s | 39 | — | — | 45 | 11 |
  | 2.6 s | 5 | — | — | — | 45 |
  | 5.6 s | 0 | — | — | 0 | 50 |

  This run used PourAt 1.6. Seeing coins still in the air at 1.5 s is why it is now 1.8.

## Open items / for the lead

- **Playtest.** This needs a live check:
  - my own completion in a round, with the call-out and the ticks;
  - one while splatted, which should play after the respawn;
  - one at the round end, which should play in the lobby from the puppet with the coin counter counting up;
  - another player's completion.

  The DevBridges can drive it without the server:

  ```lua
  local fx = game.Players.LocalPlayer.PlayerScripts.Client.Controllers.FXController.DevBridge
  fx:Invoke("QuestBurst", { Amount = 1000 })                 -- mine, from my character / the lobby puppet
  fx:Invoke("QuestBurst", { Amount = 500, Position = "Camera" })
  fx:Invoke("QuestBurst", { Amount = 250, Owner = false, CombatantId = <a bot's id> })
  local q = game.Players.LocalPlayer.PlayerScripts.Client.Controllers.QuestController.DevBridge
  q:Invoke("Inject", { Enabled = true, Week = 2961, ResetsAt = 1791763200, Slots = { ... } })
  ```

  DevBridge bursts never hold the lobby counter; only the server's Notify does.
- **Visual check of the done look and the call-out labels is still to do** (no captures were possible). The
  positions to judge:
  - `QuestReward` at `UDim2.fromScale(0.93, 0.02)`, size 0.45 × 0.46 of the Callout;
  - `QuestText` at (0.5, 1.13), size 1.15 × 0.36.

  They are runtime parts, easy to move in `HudCallouts.new`.
- **Wording to fix in your file.** `QuestConfig`'s header comment says "the client (LeaderboardController,
  FXController.QuestBurst)". The panel is filled by QuestController.
- **Rollback**
  1. Push `code/client/before/*.lua` back over FXController, HudCallouts, ProfileAdapter and LobbyController,
     checking the "New" checksums first.
  2. Delete `Controllers.QuestController`, `FXController.QuestBurst`, `Tests.Quests.QuestPanel.spec` and
     `Tests.Quests.QuestBurst.spec`.

  If you only delete `QuestController`, every guarded lookup turns the quest parts off by themselves. But
  FXController requires `QuestBurst` directly, so restore FXController before deleting `QuestBurst`.
