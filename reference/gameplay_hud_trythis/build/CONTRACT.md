# Trythis HUD build: contract (2026-10-19)

User (Liam): "Look at this plan and add this into Studio. Keep these things: 1. Weapon Selections 2. Ability Selections
3. Healthbar 4. Call-outs. Replace everything else within the Gameplay with the new redesign of the Gameplay to match how
the design of the plan looks. Go ahead in importing this and go with the recommended picks."

- Plan (motion numbers, decisions; every ★ pick is decided): `reference/gameplay_hud_trythis/PLAN.md`.
- Motion reference (the exact curves the videos show): `reference/gameplay_hud_trythis/preview/src/trythis.js`.
- Live code facts: `reference/gameplay_hud_trythis/code_map/MAP.md` (written from 10-13..10-18 mirrors; re-check in Studio).
- Figma: Splatoon UI `6bTQxv11dp3IMSu63qjgwm` › InkShot › group **Trythis** `1059:1884` (1920 × 1080 design px).

## What stays, what is replaced

| Live part (StarterGui.UI.GameplayHUDScreen.Screen) | Fate |
|---|---|
| `GunSlots` (+ WeaponName, Numbers), `Abilities`, `Player` (HP bar), call-outs (`Countdown`, `Callout`, `SpecialPrompt`, HudCallouts' team call-out), `Crosshair` rig body, `IncomingShot`, `EnemyInkBorder`, `KillBanner`, `CoinFeed`, `Version`, `Actions` | **kept as they are** |
| `Top`, `AllyPoints`, `EnemyPoints`, `Leading` | replaced by the Trythis top bar + Leading! splat (lead) |
| `Minimap` (card) | replaced by the round map (template: lead; MinimapView: minimap agent) |
| the crosshair's ink gauge (CrosshairRig `drawGauge`) | replaced by the ink arc (arc agent) |
| `KillFeed` rows | replaced by strip rows + event rows (feed agent) |
| `KeyBar` | replaced by the Settings / Leaderbord / Grenade / Lobby hints (lead) |

## Ownership (one writer per script; read anything)

| Owner | Scripts (Studio) | Local folder | Port |
|---|---|---|---|
| **lead** (main session) | `StarterGui.UI.*` templates (incl. Drafts), `…MatchHud.Screens.GameplayHUDNew`, `…MatchHud.HudKeycaps`, `…MatchHud.HudMotion`, `…MatchHud.Store`, swap / rollback, `Tests.Hud.GameplayHUDNew.spec` | `build/lead/` | 8865 |
| **arc** agent | `…MatchHud.Screens.CrosshairRig`, `ReplicatedStorage.Shared.Config.CrosshairConfig`, their specs (`Tests.Hud.CrosshairRig.spec`, gauge cases in `Tests.Hud.HudPolish`) | `build/arc/` | 8866 |
| **minimap** agent | `…Client.Controllers.MapController.MinimapView` (+ `MapController` / `MapProjection` only if unavoidable), their specs | `build/minimap/` | 8868 |
| **feed** agent | `…MatchHud.Screens.GameplayScreen` (+ children `FeedLook`, `HitInk`), `…UIController.MatchHud`, the feed model, their specs (`Tests.Hud.HudScreens` feed cases, `Tests.Hud.FeedModel.spec`, …) | `build/feed/` | 8869 |

`…` = `StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController` (MatchHud lives under it).

## Switches (every change is gated, so nothing changes live before the swap)

The new template is `StarterGui.UI.Drafts.GameplayHUDScreen_Trythis` (lead builds it), swapped in as
`StarterGui.UI.GameplayHUDScreen` at the end. **Its ScreenGui keeps `Layout = "GameplayHUDNew"`** (corrected
2026-10-19 18:40: MatchHud binds GameplayHUDNew, the call-outs' team tint, the coin feed and GameplayScreen's HudNew
feed path all test that value, and the user keeps the call-outs as they are). The Trythis design is marked by the
ScreenGui attributes `Design = "Trythis"` and `Version = "TrythisV1"`, and by the part switches below. Don't test
`Layout == "Trythis"` anywhere.
The old template (also Layout `GameplayHUDNew`, no `Design`) is parked as `Drafts.GameplayHUDScreen_HUDNew`;
rollback = swap back, no code revert. So every new behaviour must switch on an attribute only the new template carries,
and the old template must keep working exactly as today:

| Part | Switch (on the template part) | Value |
|---|---|---|
| Ink arc | `Screen.Crosshair` attribute `GaugeStyle` | `"Arc"` (absent = today's pill gauge) |
| Round map | `Screen.Minimap` attribute `MapStyle` | `"Round"` (absent = today's card) |
| Strip feed | `Screen.KillFeed` attribute `FeedStyle` | `"Strip"` (absent = today's pills) |
| Feed step-down | `Screen.KillFeed` attribute `LeadInset` (number, design px) | written by GameplayHUDNew every frame: 52 while the right-side Leading! badge shows, else 0 |

## Template contract (design px in the 1920 × 1080 frame; every GuiObject AnchorPoint 0.5, 0.5)

- `Screen.Minimap` (keeps its name: MobileController + HudKeycaps + map-open hiding use it): a section around the circle
  - `Outline` (circle, #0A0712, 232.3 px, drop shadow 0,4 / 0.35);
  - `MapScreen` > `MapClip` (**CanvasGroup**, circle via UICorner 0.5, 224.6 px, centre at **(220.8, 841.8)**;
    `GameplayScreen:MountMinimap` mounts `InkMinimap` into it at full size as today);
  - `Pill` > `Label` ("MAP"), `Keycap` > `Key` ("M"): above the circle. Attribute `MapStyle = "Round"`.
- `Screen.KillFeed`: attribute `FeedStyle = "Strip"`, rows right-aligned at x **1889.7**, first row top **y 217**, row
  height **33.6**, step **38.4**, up to 5 rows (no row template needed: rows are built in code). `LeadInset` as above.
- `Screen.Crosshair`: attribute `GaugeStyle = "Arc"` (the rig draws the arc itself).

## Rules for every session

- One Studio (`list_roblox_studios`; Edit only). Don't start, stop or act in a playtest; if the Edit DataModel is gone,
  wait. Only lead playtests, at the end.
- Push code only with the roblox-ui-go-live scripts (`gen_pull.py` → `before/`, `gen_push.py` with `expect` checksums),
  served from your own folder on your own port. Never edit a script you don't own; never touch `StarterGui.UI`.
- Specs: run only your filters (`TestRunner.RunDetailed({ Filter = … })` through `ServerStorage.DevTools.FreshRequire`);
  the old template must still pass its specs.
- Close every ChangeHistory recording you open (pcall the body).
- Record your work in `build/<part>/CHANGES.md` (scripts changed with bytes / checksums before → after, what each
  switch does, specs run, anything not done). Tell lead (your final report) the exact asset ids and attributes the
  template needs.
