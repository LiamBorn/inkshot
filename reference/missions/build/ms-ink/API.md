# MissionsInk API (ms-ink, for the binder)

`StarterPlayer.StarterPlayerScripts.Client.Controllers.PassController.Missions.MissionsInk` (ModuleScript, child of the
stub binder). Local copy: `MissionsInk.lua` here. Checksum = `(h*31+byte) mod 2^32`.

The contract's signatures hold (CONTRACT.md §5). Additions are optional extra arguments.

| Call | What it does | Notes for the binder |
|---|---|---|
| `MissionsInk.new(FlyLayer, { Splat = Templates.Splat, Drop = Templates.Drop, Size = Switches.InkSize, TimeScale = Switches.InkTimeScale })` | the ink | Finds the sibling MissionsMotion itself; `Motion = MissionsMotion` may be passed. Optional: `Tier = fn -> "High"/"Medium"/"Low"`, `Pixel = fn` (screen px per design px for droplet sizes; default FlyLayer height / 1080), `Seed`. |
| `ink:ClickSplat(button, color, opts?) -> handle?` | I3: the button's own splat lands at its left end, holds 0.35 s, dries 0.20 s Quad In | `{ Centre = true }` for the "+" squares. `opts.Drops`: the preview's counts are BACK 7, "+" 6, RESET confirm 6, SURE? 5 (red), deny 3 (dark, `T.Reset.Deny.Drops`); the default is `T.Press.Splat.Drops` = 6. Colour = the colour the click leaves the button (SURE? press: Red). |
| `ink:SelectSplat(claimBtn, on, Colors.Green)` | D27: CLAIM's selected splat | Works only on a button named `ClaimBtn` (unless `SelectSplat = "Hover"`). Ignored when the button isn't Visible. |
| `ink:ClaimLand(claimBtn)` | I5 / I11: `ClaimBtn.Splat` lands, 10 drops | Also lets go of its selection splat (the preview's `hover(false)` at the click). |
| `ink:ClaimDry(claimBtn, Colors.Claimed)` | I11: takes #1B1B1B, dries | Call it when the server answers Ok, at any time: the colour starts at land + 0.08 s, the dry at land + 0.30 s (never sooner than 0.22 s after the call). A refused claim: `ClaimDry(claimBtn)` with no colour dries it green. |
| `ink:TabSplat(TabSplat, tab)` | I2: jumps to `tab` 0.04 s later and lands (6 drops) | On the tab it already marks it lands again at once. That covers a click on the open sub tab, and `TabSplat(DailySplat, DailyBtn)` on a DAILY click. |
| `ink:OpenFlash(RewardPanel, { Splats = { DailySplat, TabSplat } })` | I1: the panel flash (+0.02 s built in) | The second argument lands both selected-tab splats at +0.12 s with 6 drops each (`T.Open.TabSplats`). Without it only the flash plays. |
| `ink:Land(target, color, preset, opts)` | I6 / I9 | `T.Claim.RingSplat` / `T.Claim.TagSplat` can be passed as `opts` as they are. RingSplat carries `Delay = 0.75`, so either call it at the claim's start or strip the Delay when calling at +0.75. A target named `DailySplat` / `TabSplat` lands itself. |
| `ink:Dot(target, color, drops)` | I7 / I8 | Pass `T.Claim.CounterDot` / `T.Reset.Dot` as `drops` (a table): their `Size` (1.6 / 0.9) comes through. A plain number uses the kit's 2.2. A TextLabel target (I8: the card's Title) uses its TextBounds. |
| `ink:Close(seconds?)` | I10 | Default `MissionsMotion.closeLength(10)` = 0.46 s. |
| `ink:Step(dt) -> busy` | the ink's own clock | Deterministic: only Step moves it. A moment fired between Steps shows its start pose at once. |
| `ink:Clear()` / `ink:Destroy()` / `ink:Inspect()` / `ink:IsBusy()` / `ink:SplatOf(button)` | | Clear on Hidden; Destroy removes everything MissionsInk made. |

What it makes (all non-Archivable, attribute `MissionsInk = true`, resting at transparency 1 + Visible false):
- `ClickSplat`: an ImageLabel child of each clicked button, ZIndex = its lowest child − 1, so it sits behind all its art and rides its UIScale (press squash, hover).
- `ClickSplatHolder`: only for a button with no GuiObject children, whose own Image is its art. It is a sibling copying the button's layout, at the button's ZIndex − 1.
- `InkSplat` holders (kit splats I1 / I6 / I7 / I8 / I9): in the target's parent, at the target's ZIndex − 1 (SettingsInk's rule).
- `Droplet`s: in the layer (FlyLayer).
- `InkLand` UIScale: on a landing TabSplat / DailySplat / ClaimBtn.Splat while it lands (removed at rest).

Template names it relies on (CONTRACT §2): `Templates.Splat`, `Templates.Drop`, `ClaimBtn`, `ClaimBtn.Splat`, `DailySplat`, `TabSplat`.
