# Gameplay Polishing → live match HUD (WIP place, 2026-10-06)

User request: make the imported Figma "Gameplay Polishing" frame (`Drafts.GameplayPolishingScreen`) live, with:

1. **Double Splat** for any important feed (Double Splat, Triple Splat, Revenge, …).
2. **The damage indicator** replaces the game's current one: it pops up toward wherever incoming damage comes from.
3. **1 Minute Left** pops up only at 1 minute and at 30 seconds left in the match.
4. **The map card, bottom left**, stays on screen: TAB opens the map, with teammates you can Super Jump to.
5. **The health bar** sits above enemies' avatars, so whoever is targeting them sees how much health is left.
6. **Special Ability! Press F** tells you the special is ready, and carries any other small notification.
7. (Added mid-task) **The countdown** plays in the match's last 10 seconds and turns from green to red at 3
   seconds left.

## What each piece does now

| Piece (GameplayHUDScreen.Screen.…) | Where | Behaviour |
|---|---|---|
| `KillBanner` | under the crosshair, 0.68 × Figma | The viewer's feats from `Models/KillFeats`, one at a time: pops in with a wobble, holds 1.55 s, shrinks away. A bigger chain replaces the one showing (Double → Triple). |
| `IncomingShot.Indicator` | look only (hidden) | `DamageArcs` draws one copy per damage source on the ring around the crosshair, turned toward the attacker's live position, fading after the hits. It replaces the ink crescents and keeps the arrow's own pink. |
| `Callout` | as in Figma (right of centre) | "1 Minute Left!" / "30 Seconds Left!" as the round clock crosses 60 s / 30 s (or the server's OneMinuteLeft, never twice): slides in from the right, holds 2.6 s, slides out. Not in overtime, not for a mark passed before you joined. |
| `Countdown` | above the crosshair, 0.77 × Figma | Last 10 s of the round: 10 … 1 in the ring, each second popping. Green until 4; from 3 the ring is tinted red and the number turns red. Hidden at 0 and in overtime. |
| `Minimap` | bottom left (PC / console); top left on touch | Live minimap (MapController's MinimapView: turf, teammates, visible enemies, you) on the card's screen. The keycap shows TAB on keyboard (Tab holds the map), the pad's map button on console, and hides on touch, where tapping the card opens the map. |
| `EnemyHealthbar` | look only (hidden) | `EnemyBars` copies it into a BillboardGui above each enemy's head (HeadTop; SquidTop in squid form). A bar shows while you aim at that enemy, or for 4 s after it loses HP (your hit shows it at once). Never for teammates, splatted enemies or enemies hidden in their ink. Walls hide it, and the fill follows HP with a white damage ghost. |
| `SpecialPrompt` | as in Figma (bottom centre); above the loadout row on touch | "Special Ability! Press F" (the device's key; "Special Ability Ready!" on touch) when the special fills up, gone once it is used. Every other short call-out goes here too (GO!, OVERTIME!, Super Jump messages). The pill fits its words. |

The killstreak bar moves up 250 px on PC / console to make room for the map card; on touch it stays where it was.

## Template (`StarterGui.UI.GameplayHUDScreen`)

- **Backup**: `StarterGui.UI.Drafts.GameplayHUDScreen_Group356_PrePolish` (the HUD before this change).
- `make_live.lua` copied the 7 sections from `Drafts.GameplayPolishingScreen.Screen` into the live `Screen`.
  - Every GuiObject keeps AnchorPoint 0.5, 0.5.
  - Each part has a `Note` attribute saying what drives it.
  - Parts that move on touch carry `TouchPosition` (and `TouchSize`) attributes; edit those to move them on phones.
- The draft `Drafts.GameplayPolishingScreen` is unchanged and stays as the import record.

## Scripts

| Script | Change |
|---|---|
| `MatchHud.Models.KillFeats` (new) | Pure model of the viewer's feats: Double / Triple / Quad / Multi Splat (each splat within 4.5 s of the last), Shutdown (victim on a 3+ streak), Revenge (once, on whoever last splatted you), Splat Streak x5 / x10 …, First Splat (the match's first splat is yours). |
| `MatchHud.Screens.HudCallouts` (new) | Banner, countdown, time call-outs, notification pill. Frame-clock animations (UIScale / Position / Rotation only), so screen transitions and specs aren't affected. |
| `MatchHud.Screens.EnemyBars` (new) | The enemies' BillboardGui health bars (pooled, at most 8). |
| `MatchHud.Screens.DamageArcs` | `DamageArcs.new(root, { Indicator })`: the designer's arrow instead of the ink crescent. Without the option, nothing changes. |
| `MatchHud.Screens.GameplayScreen` | Hides the driven parts; device layouts (`TouchPosition` / `TouchSize`); the map card's keycap; `:MountMinimap` / `:GetMinimapFrame`. |
| `MatchHud` (main) | Builds the new pieces. Feats → banner; toasts → pill (the old toast line stays for screens without the pill); OneMinuteLeft → call-out; steps everything; `:MountMinimap`, `:GetMinimapFrame`, `:PreviewPolish`. |
| `MatchHud.Store` | Combatants get `State` (the replicated CharacterState id). |
| `MatchHud.Preview` | Scenes take `Remaining` (seconds left, e.g. 8 to see the countdown); the Round scene uses the real one-minute call-out. |
| `UIController` | `Attachment` option (CharacterVisualController:GetAttachment); `MountMinimap` reaches the HUD; `GetMinimapFrame` returns the card; DevBridge `"Polish"` command. |
| `MobileController` | On touch, the HUD's map card is the MAP target (no standalone MAP button while it shows). |
| `MobileController.TouchLayout` | With a live minimap, SETTINGS sits beside it. |
| `MapController` | The minimap is drawn and the turf raster refreshed only while the card is on screen; while it is, the closed-map step runs at Chat 28's 20 Hz (6 Hz otherwise). |

## Studio previews (DevBridge, Client datamodel)

```lua
local bridge = game.Players.LocalPlayer.PlayerScripts.Client.Controllers.UIController.DevBridge
bridge:Invoke("Scene", { Name = "Round", Remaining = 8 })      -- the countdown (red from 3)
bridge:Invoke("Polish", { Banner = "Double Splat", Kind = "Chain" })
bridge:Invoke("Polish", { TimeCallout = 30 })                   -- "30 Seconds Left!"
bridge:Invoke("Polish", { Notify = "Special Ability! Press F" })
```

## Re-apply after an InkSync / Rojo overwrite

- **Sources**: `code/received/` holds them before the change, `code/new/` after, and `code/patches/*.patch` the
  diffs. To re-apply one: `patch -o out.lua synced.lua code/patches/<Name>.patch`.
- **Push**: `code/push.lua` pushes everything with checksum guards. It needs `code/new` served on port 8796.
- **Template**: `make_live.lua` redoes it. It refuses to run twice.

## Studio checksums (`(h*31+byte) mod 2^32`)

| Script | Before | After |
|---|---|---|
| MatchHud | 3012679288 | 3355425528 |
| MatchHud.Screens.GameplayScreen | 3912324827 | 1397845399 |
| MatchHud.Screens.DamageArcs | 3913441635 | 3037827662 |
| MatchHud.Store | 3848997976 | 544883104 |
| MatchHud.Preview | 3211479904 | 1462228349 |
| UIController | 703686011 | 3653609899 |
| MobileController | 3463669657 | 2602499880 |
| MobileController.TouchLayout | 2815731644 | 2787617108 |
| MapController | 1060101465 | 3447942516 |
| Tests.CrossPlatform.TouchLayout.spec | 1498155421 | 2857269343 |
| MatchHud.Models.KillFeats (new) | | 2407579280 |
| MatchHud.Screens.HudCallouts (new) | | 742340411 |
| MatchHud.Screens.EnemyBars (new) | | 1017709287 |
| Tests.Hud.HudPolish.spec (new) | | 2207815407 |

## Verified

- **Tests**:
  - New `Hud/HudPolish.spec`, 12 tests: the feats; the countdown (green, red from 3, gone at 0 / in overtime);
    the 60 s / 30 s call-outs, once each and not for a late join; the pill (special prompt, cut-in, fit, gone when
    used); the banner queue and chain take-over; the indicator arrows on the ring; the map card's key and the touch
    places; the layout clearances; the enemy bars (hurt, aimed, teammate, swimmer, linger, OnHit, Hide).
  - One new `TouchLayout.spec` test: SETTINGS beside a live minimap.
  - **Full suite: 3234 passed, 0 failed, 88 skipped**, with Studio drawing.
  - A later re-run with Studio in the background failed only the lobby / UiFx tween-timing specs (LobbyDrips,
    LobbySpawnShine, UiFx, UiFxOoze). Their tweens can't advance when Studio isn't drawing; this change doesn't
    touch them.
- **Edit-mode previews** of the live template at 1918 × 1080 through the real modules:
  - `preview_pc_edit.jpg`: countdown red "3", "30 Seconds Left!", "Double Splat", "Special Ability! Press F", the
    map card, two damage arrows.
  - `preview_touch_edit.jpg`: the card top left, the killstreak bar back down, "Special Ability Ready!" above the
    loadout row, "Revenge".
- **Playtest** (the bot round, Capture the Flag, deployed through the LobbyController DevBridge):
  - `playtest_minimap_toast.jpg`: the live minimap on the card (turf, 8 dots, the "you" arrow, keycap TAB), and the
    mode's "FLAG RETURNED!" in the pill.
  - `playtest_countdown_banner.jpg`: the preview scene with `Remaining`. Real CombatantEliminated events gave
    "Double Splat" then "Triple Splat" (and "Multi Splat" on a re-run: the frozen preview clock chained them),
    with the red "3" countdown and the pill.
  - `playtest_damage_arrows.jpg`: the "Hurt" scene, three arrows toward three attackers.
  - Enemy bars over real bots: up to 4 at once, fills following their HP, 0 HUD errors. A capture of them timed out
    because Studio stopped drawing.
  - After that check the bars' minimum size went up (60 px wide) to stay readable on far enemies (they were 71 × 5.5
    px at 134 studs).

## Follow-up, same day (user request)

1. **The damage arrow wears the attacking team's ink.**
   - `IncomingShot.Indicator` is now white art: `tint/IndicatorTint.png` → rbxassetid://90333409268005, made from
     the Figma arrow with its shading and black outline kept.
   - A new child `Shine` holds the white highlights: `tint/IndicatorShine.png` → rbxassetid://97402449208236.
   - DamageArcs sets each arrow's `ImageColor3` to the arc's colour (MatchHud passes `store:InkColor(attacker)`, or
     red for damage with no attacker) and fades the shine with it.
   - The template keeps the design's pink as ImageColor3; the original pink art's id is the `PinkImage` attribute.
2. **The map card.**
   - The TAB / MAP bar (Pill + Keycap, outlines and shadows) is 0.7 of its Figma size, scaled about the keycap's left
     edge so it still sits astride the phone's top edge.
   - The whole map now fills the phone screen: `Minimap.MapScreen.MapClip` is a CanvasGroup with the screen art's
     corner radius (UICorner 0.127). GameplayScreen mounts the minimap there at full size with the root attribute
     `Fill`.
   - MinimapView then drops its letterbox (the map's aspect constraint), so the whole map stretches over the screen.
     For Tidewater (200 × 352 studs in a 177 × 284.5 screen) that's about 9.5 % wider; cropping instead would cut
     off the spawn bases.
3. **`Actions.MapKey` ("Map M", bottom right) is removed** from the template; Reload stays where it was.

| Script | Before | After |
|---|---|---|
| MatchHud.Screens.DamageArcs | 3037827662 | 2694182656 |
| MatchHud.Screens.GameplayScreen | 1397845399 | 4229369439 |
| MapController.MinimapView | 271973244 | 4241665423 |
| Tests.Hud.HudPolish.spec | 2207815407 | 3156121102 |

- **Template**: `make_live2.lua` (refuses to run twice).
- **Patches**: `code/patches2/` (DamageArcs, GameplayScreen, HudPolish.spec against `code/new`; MinimapView against
  `code/received`).
- **Tests**:
  - HudPolish has 13 tests, with new checks for the tint and shine, the full-size mount in MapClip, the bar size,
    the missing Map hint, and MinimapView's Fill.
  - The Map specs (171) and CrossPlatform (79) pass.
  - **Full suite: 3235 passed, 0 failed, 88 skipped** with Studio drawing. The lobby / UiFx specs that failed while
    Studio was in the background pass again.
- **Captures**:
  - `followup_preview_edit.jpg`: arrows in three inks, a stand-in map filling the rounded screen, the smaller bar,
    no Map hint.
  - `followup_playtest_map.jpg`: the real Tidewater minimap filling the phone, measured at 177 × 284 px.
  - `followup_playtest_arrows.jpg`: magenta arrows from the magenta attackers.

## Reload in the corner (user request, same day)

- **Change**: `Actions.ReloadKey` ("Reload R") moved into the bottom-right corner where the removed "Map M" hint was.
  It is right-aligned to that hint's old right edge, x 1743 … 1894 at y 997, keeping its 151 × 46 size, so its R key
  sits under the weapon slots' key caps.
- **How**: template only, recorded in ChangeHistory.
- **Spec**: HudPolish asserts Reload's right edge is 1894. HudPolish.spec 3156121102 → 3800763959
  (`code/new3`, patch `code/patches2/HudPolish.spec.reload.patch`).
- **Tests**: full suite 3235 passed, 0 failed, 88 skipped with Studio drawing.
- **Capture**: `followup_reload_corner.jpg`.

## One column of keys on the right (user request, same day)

"Settings", 1, 2, 3 and "Reload" are aligned. Their key caps (K, 1, 2, 3, R) share one right edge at x 1886 of the
1920 design, which was already the Settings cap's and the slot caps'.

- **Reload**: `Actions.ReloadKey` moved 8 px left, to x 1735 … 1886. It's still in the bottom-right corner.
- **Slot caps**:
  - Until now they drifted in game. Each weapon slot scales about its centre (active 1.1, others 0.94, plus UiFx's
    hover), so the active slot's cap sat ≈ 19 px right of the others.
  - GameplayScreen now pins each slot's `Keycap` every frame (`_pinKeycaps`): it counter-scales the cap's position
    and size, so the cap keeps its authored place and size whatever the slot's scale.
- **Check**: in a preview with slot 1 active (1.10×) and slots 2–3 idle (0.94×), all five caps' right edges measured
  1884 px in the 1918 px viewport, which is 1886 in design px.
- **Tests**: HudPolish asserts the shared right edge and the pin (grow 1.1 / 0.94). Full suite 3235 passed, 0 failed,
  88 skipped.

| Script | Before | After |
|---|---|---|
| MatchHud.Screens.GameplayScreen | 4229369439 | 608032047 |
| Tests.Hud.HudPolish.spec | 3800763959 | 4084946281 |

Sources are in `code/new4`; patches in `code/patches3`.

## Kill banner under the leaderboard (user request, same day)

The kill banner is now 0.85 of Figma (it was 0.68), centred just under the player leaderboard. To make room:
- the final countdown moved below the crosshair;
- the 1 Minute / 30 Seconds call-out moved right of the banner, at 0.8 of its size.

Details, checksums and captures: `../killbanner_move/CHANGES.md`. HudPolish.spec: 4084946281 → 1080121826.
