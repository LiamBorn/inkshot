# DeathScreen → the live splatted screen (WIP place, 2026-10-06)

User request: "Make the deathscreen that you just imported live. Then remove the current one within the gameplay".

- **Live:** `StarterGui.UI.SplattedScreen` is now the Figma **DeathScreen** import (Splatoon UI › Gameplay HUD ›
  DeathScreen `486:474`, imported as `Drafts.SplattedScreen_Deathscreen`; see `../deathscreen_export/README.md`).
- **Out of the game, kept:** the previous screen (Figma Group 310) is parked as
  `StarterGui.UI.Drafts.SplattedScreen_Group310` (`Enabled = false`). The game and the tests ignore drafts. It was
  not deleted, so it can be swapped back (see **Roll back**).
- The screen keeps the registered name `SplattedScreen`. Keys, ScreenPolicy, UiScreens and the other specs are
  unchanged and still pass.

## What the player sees

| Part (`SplattedScreen.Screen.…`) | Behaviour |
|---|---|
| `Border` | The slime border in the **killer's ink** (the enemy team's ink when nobody gets the credit). Its white highlights stay white. It floods in from the edges and pulls back into the frame, as before. |
| `SplatCard` | Springs in under the flood. |
| `SplatCard.KillerName` | The killer's name, or the cause when nobody gets the credit (e.g. "The sea"). |
| `SplatCard.Splat`, `Droplet` | The jelly splat and the droplet in the **killer's ink**, with white shine. |
| `SplatCard.AvatarWell` | The killer's **avatar headshot**, clipped round. Players show their own avatar; bots show the `AvatarUserId` they wear. The person icon shows when there is no one to credit. |
| `SplatCard.Countdown` | Seconds to the automatic respawn, with a bump each second ("GO" at 0). |
| `SplatCard.RespawnLabel` | **RESPAWN NOW:** "Respawn", dimmed, until about 2.5 s after the splat. Then green "Respawn Now" with a pop, the ready sound and the Jump key on a key cap at the countdown's corner (SPACE on keyboard, the pad's A on console, no cap on touch). Clicking or tapping the countdown or the label, or pressing Jump, respawns at once. Then it reads "Respawning...". The server still decides. |
| `SuperJumpHint` | "Hold **TAB** To Plan A SuperJump" on keyboard (the same key as the HUD's map card), the pad's map button on console, and "Tap **MAP**" on touch. |

**Not carried over from Group 310** (the new design has no place for them):
- **The killer's weapon disc:** the design shows the killer's avatar instead.
- **The bar filling toward the automatic respawn:** the countdown well shows the time instead.
- **Growing drips:** the new border's drips are part of its art, so they don't animate.

## Template (`make_live.lua`, Edit mode, run once; it refuses to run twice)

1. It checks every part it needs before changing anything.
2. It moves the Group 310 screen to `Drafts.SplattedScreen_Group310` and sets it to `Enabled = false`.
3. It moves the draft up as `StarterGui.UI.SplattedScreen` (attribute `FigmaNode`).
4. Killer's ink:
   - The 8 border tiles, `Splat` and `Droplet` now use **white art** (the binder sets `ImageColor3` = the killer's
     ink).
   - Each one has a `Shine` child with its white highlights (attribute `NoTint`).
   - `Splat` and `Droplet` carry `InkTint`.
   - The template keeps the design's magenta (224, 0, 208) as `ImageColor3`, so Studio shows the design. The
     original magenta art's id is each image's `PinkImage` attribute.
   - The tint and shine were split from the magenta exports (`v = max(R, B)`, `white = G/255`). Rebuilt in
     magenta, they match the original within about 1/255.
   - `Border` has `BaseShade` 0.851, the border's outer tone, which the binder's solid flood panels use.
5. ZIndex: `Border` 0, `SplatCard` 5, `SuperJumpHint` 6, so the card and hint sit above the flood panels.
6. A new `AvatarClip.Photo` image holds the headshot.
7. Every GuiObject is anchored at 0.5, 0.5: 0 exceptions.

**Tint art** (`../deathscreen_export/tint/assets.json`):

| Art | Tint | Shine |
|---|---|---|
| Border r0c0 | 136878670331133 | 120505159147048 |
| Border r0c1 | 135903511375676 | 131968188606283 |
| Border r0c2 | 117833095051554 | 135871549323122 |
| Border r1c0 | 140169663893507 | 73519620237331 |
| Border r1c2 | 80232260237758 | 102005520115009 |
| Border r2c0 | 77467090568621 | 100543914529717 |
| Border r2c1 | 125818436839248 | 74890917454226 |
| Border r2c2 | 98986484513418 | 77093464494207 |
| Splat | 112711447809673 | 105984343343329 |
| Droplet | 84428461470346 | 93631142647517 |

## Scripts

| Script | Before | After |
|---|---|---|
| `MatchHud.Screens.SplattedScreen` | 1790327860 | 3923430146 |
| `MatchHud` | 3355425528 | 1962660691 |
| `Tests.Hud.SplattedScreen.spec` | 2978428458 | 4231074381 |

Checksums are `(h*31+byte) mod 2^32`.

**`MatchHud.Screens.SplattedScreen`** reads the layout from the screen's parts, so it drives either screen:
- `Border` or `InkBorder`, and `SplatCard` or `SplatBanner`.
- On the Deathscreen layout:
  - `NoTint` images keep their colours; `InkTint` images get the killer's ink.
  - `Border.BaseShade` sets the flood panels' tone.
  - `AvatarClip.Photo` shows `rbxthumb://type=AvatarHeadShot&id=<KillerUserId>&w=150&h=150`, or the `Glyph`
    without one.
  - `Countdown.Well.Seconds` counts down.
  - The binder adds an invisible `RespawnButton` over the countdown and its label, and a `RespawnKey` cap (a copy
    of the hint's `TabKey`) that shows only once RESPAWN NOW is usable.
  - The label's text comes from the new `respawnLabelText(state, pending)`.
  - The hint uses `HoldLabel` and `TabKey.Keycap.Key`.
- `Inspect().View` reports `Layout` ("Deathscreen" / "Group310") and `Avatar`.

**`MatchHud`:**
- The death info carries `KillerUserId`: the killer's `AvatarUserId`, else their `UserId`.
- The hint's key is `GameplayScreen.mapKeyText(device)` (TAB on keyboards).

**`Tests.Hud.SplattedScreen.spec`** has 21 tests:
- the new template's parts;
- the flood and the ink paint (white art, the shines left white, BaseShade);
- the headshot, and the person icon without one;
- the countdown on `Seconds`;
- "Respawn" → "Respawn Now" → "Respawning...", the press area and the key cap;
- the hint per device;
- a rollback test that drives `Drafts.SplattedScreen_Group310`.

## Verified

- **Tests:** full suite **3237 passed, 0 failed, 88 skipped**.
- **Playtest** (bot round, the real HUD):
  - `playtest_preview_magenta.jpg`: the DevBridge "Death" scene.
    - The killer has no avatar, so the person icon shows.
    - Countdown "4", dimmed "Respawn", the TAB hint.
  - `playtest_sea_respawn_now.jpg`: a real death in the sea.
    - The screen is in the enemy team's blue (nobody to credit), reading "The sea".
    - Green "Respawn Now" with the SPACE key cap at 2 s left.
  - **RESPAWN NOW, a real click on the countdown:**
    - It landed 0.2 s after the label turned green, and the button fired.
    - The character respawned 0.1 s later, about 2 s before the timer.
  - `playtest_headshot.jpg`: a killer wearing an AvatarUserId; the headshot shows, clipped round.
  - Touch (device override):
    - The hint reads "Tap MAP To Plan A SuperJump", and the countdown has no key cap.
    - Not shown while splatted: the touch MAP button that "Tap MAP" points to. MobileController is meant to show it
      whenever the HUD's map card is hidden. That logic is unchanged here and wasn't checked.

## Studio previews (DevBridge, Client datamodel)

```lua
local bridge = game.Players.LocalPlayer.PlayerScripts.Client.Controllers.UIController.DevBridge
bridge:Invoke("Scene", { Name = "Death" })    -- the preview death (a killer without an avatar)
bridge:Invoke("Inspect").Splatted.View         -- Layout, ButtonText, Count, InkColor, Avatar
bridge:Invoke("Freeze", true)                  -- hold the frame for a capture (false resumes)
bridge:Invoke("EndPreview")
```

## Re-apply after an InkSync / Rojo overwrite

- **Sources:**
  - `code/received/` holds them before the change, and `code/new/` after.
  - `code/patches/*.patch` holds the diffs. To re-apply one: `patch -o out.lua synced.lua code/patches/<Name>.patch`.
- **Push:** `code/push.lua` pushes all three with checksum guards. Serve `code/new` on port 8795 first.
- **Template:** `make_live.lua` redoes the swap.

## Roll back

In Edit mode:
1. Move `StarterGui.UI.SplattedScreen` into `Drafts` as `SplattedScreen_Deathscreen`.
2. Move `Drafts.SplattedScreen_Group310` back to `StarterGui.UI` as `SplattedScreen`.

No script change is needed: the binder still drives the Group 310 layout, which the spec's rollback test checks.

## Touch check (user request, same day): the MAP button while splatted

Checked in a playtest with touch forced (MobileController `ForceTouch`, UIController `Device "Touch"`).

- **Splatting:** the touch controls switch to map-only mode.
  - The HUD's map card hides, so MobileController draws the standalone **MAP** button, top left. It is the only
    control left on screen.
  - The death screen's hint reads "Tap MAP To Plan A SuperJump".
  - See `touch_splatted_map_button.jpg`. That death was credited to a bot, so its avatar headshot shows too.
- **Tapping MAP** opens the Super Jump map over the death screen, with its bar "Tap a teammate: you Super Jump
  there after respawning · Tap MAP to close" (`touch_splatted_map_open.jpg`). Tapping again closes it.
- **A real finger is not blocked:** no Active object or button sits over the MAP button. The border tile's art
  covers the button's left edge, but it doesn't take input.
- **Not changed (cosmetic):**
  - The touch controls (InkTouch, DisplayOrder 7) draw under the death screen (22), so the slime border's top-left
    corner hides the MAP button's left edge.
  - With the map open, StageMapScreen (23) drew its bar over the death screen's "Respawn" label and hint. After
    this check the other session (stage map) lifted the bar above them (StageMapScreen 4031616531). At the user's
    request it then made the death screen hide while the map is open, and come back when the map closes; the
    map counts down "Respawn in N" instead (verified live; MatchHud's SetShown gate, on top of 1962660691: MatchHud is now 1135417782, with a SetShown gate and MatchHud.splatGate), so the MatchHud row in **Scripts** above is no longer the latest, and `code/push.lua` will refuse MatchHud (re-apply from `code/patches` instead).
