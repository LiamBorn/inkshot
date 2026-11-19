# Splatted screen + RESPAWN NOW — WIP place changes (2026-10-01)

The gameplay death screen (UIController `Widgets/DeathScreen`) now draws the authored template
`StarterGui.UI.SplattedScreen` (Figma "Splatoon UI" Group 310). It is animated like the INKWAVE clip
(flood in, hold, recede into the goo frame, drips that keep lengthening, card spring, countdown bumps,
own-colour reveal on respawn). The new RESPAWN NOW button lets a splatted player skip the rest of the
respawn timer.

Everything was edited directly in Studio (WIP place, group "NightKillerYT X LiamBorn"). If the place's
scripts are synced from another source tree ("InkSync"), apply the same changes there or the next sync
will overwrite them. Files in this folder are byte-identical to the Studio copies (checksummed).

## Colours

| Part | Colour |
|---|---|
| Flood, goo frame, drips, flood panels | the killer's ink (`Directory:InkColorOf(killerId)`, so the killer's team colour); no killer = the enemy team colour |
| Splat behind the name | killer ink, 12 % toward white |
| Countdown badge | killer ink |
| Weapon pictogram on the disc | killer ink, 45 % darker |
| RESPAWN NOW face and progress fill | the player's own ink (`ctx.LocalColor()`) |
| Respawn reveal | the player's own ink |

## RESPAWN NOW: where it lives and how it works

- **Position**: it moved from the top of the screen into the card (`SplatBanner.RespawnPrompt`), to the
  right of the countdown badge. Design rect (1530, 767, 300×138) on the 1920×1080 frame, vertically
  centred on the badge. That puts it in the bottom-right corner (thumb reach on phones), next to the
  number it shortens, and it scales and springs with the card.
- **Timing**: it appears dimmed with the card and arms `PlayerConfig.Respawn.RespawnNow.MinDelay` (1.5 s)
  after the splat. It hides when less than `MinRemaining` (0.3 s) is left, and when the mode has no
  respawn timer (respawns off, match ending).
- **Input**: click or tap it, or press Jump (Space / gamepad A; the key cap shows the device's key and is
  hidden on touch). While it is up, the mouse cursor is freed (keyboard/mouse only) so it can be
  clicked, and it locks again on respawn.
- **Network**: the client sends `RequestRespawnNow` (empty payload, rate limit 3 burst / 1 per s).
  `MatchService` checks it against `RespawnNowRules` using server state only, then calls
  `RespawnService:SpawnNow`. A press sends one request; an unanswered one re-arms after 2 s.

## New files

| Place path | Local copy |
|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Widgets.DeathScreen` (rewritten) | `DeathScreen.lua` |
| `ServerScriptService.Server.Services.MatchService.RespawnNowRules` (ModuleScript) | `RespawnNowRules.lua` |
| `ServerStorage.Tests.UI."DeathScreen.spec"` (17 tests) | `DeathScreen.spec.lua` |
| `ServerStorage.Tests.Match."RespawnNow.spec"` (11 tests) | `RespawnNow.spec.lua` |

The DeathScreen public API is unchanged: `Show / Update / Respawn / Hide / IsShowing / GetTint /
GetHeadline / SetHintKey / Step / Destroy`, plus `floodScale` and `irisScale`. These are new:

- `SetRespawnKey(key)`, `TryRespawnNow(now?)`, `WantsCursor()`, `Inspect()`
- `DeathScreen.new(ctx, template?)` (specs inject the template)
- pure helpers `dripLength`, `respawnNowState`, `headlineFor`

## Template `StarterGui.UI.SplattedScreen` (edited)

1. `Screen.RespawnPrompt` moved into `Screen.SplatBanner`:
   - AnchorPoint (0.5, 0.5); Position (1.2047714, 0, 0.4396285, 0); Size (0.2982107, 0, 0.4272446, 0); ZIndex 44
   - every DX/DY attribute below it shifted by (+386, +638)
2. Added `SplatBanner.RespawnPrompt.RespawnButton.KeyCap`, the Jump key sticker:
   - Frame, ink fill, white 3 px stroke (BaseThickness 3), rotated 6°
   - TextLabel `Key` "SPACE"
3. Added `Screen.SuperJumpHint`, "Hold [TAB] to plan a Super Jump":
   - dark pill, bottom centre; design rect (680, 1020, 560×46)
   - `Prefix` TextLabel, `KeyCap` Frame (containing `Key`), `Suffix` TextLabel
   - on touch the code shows "Tap [MAP]"
4. `SplatBanner.WeaponName.Text` is now white with a black 3 px UIStroke (BaseThickness 3). The old grey
   was unreadable on an ink-coloured splat.
5. Each `InkBorder.Drips.DripNN` has new attributes:
   - `PixelSize` (Vector2), `StretchFrom`, `StretchTo` (pixel rows of the drip's stem)
   - the code stretches only that band, so drips lengthen while their drops stay round
   - if you replace a drip image, update these or delete them; without them the drip only slides out

The template's `Enabled` is left as it was. The widget clones the template and switches off the static
copy that character spawns put in PlayerGui.

## `ReplicatedStorage.Shared.Config.PlayerConfig`

In `Respawn`, after `BarrierFloorOffset`:

```lua
		-- RESPAWN NOW on the splatted screen (UIController DeathScreen -> RequestRespawnNow -> MatchService
		-- RespawnNowRules): a splatted player may skip the rest of the respawn timer once MinDelay seconds
		-- have passed since the splat, unless less than MinRemaining seconds are left anyway.
		RespawnNow = {
			Enabled = true,
			MinDelay = 1.5,
			MinRemaining = 0.3,
		},
```

## `ReplicatedStorage.Shared.Networking.Remotes`

After `RequestLeaveMatch`:

```lua
	RequestRespawnNow      = c2s("ClientReady", "MatchService", 3, 1, "RESPAWN NOW on the splatted screen: skip the rest of the respawn timer (empty payload table; MatchService RespawnNowRules decide)."),
```

## `ServerScriptService.Server.Services.MatchService`

1. **Header**: a bullet describing RESPAWN NOW. The handler lives in MatchService because RespawnService
   keeps no network handlers (Tests/Damage/NoClientDamage).
2. **Services and requires**:
   - `local Workspace = game:GetService("Workspace")`
   - `local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)`
   - `local RespawnNowRules = require(script.RespawnNowRules)`
3. **`Init`**, after the RequestLeaveMatch registration:
   ```lua
   	-- RESPAWN NOW. Net checks direction, rate (Remotes) and shape (RespawnNowRules) first.
   	Net.Server.SetValidator("RequestRespawnNow", RespawnNowRules.validateRequest)
   	table.insert(
   		connections,
   		Net.Server.On("RequestRespawnNow", function(player: Player, _payload: any)
   			MatchService:HandleRespawnNowRequest(player)
   		end) :: any
   	)
   ```
4. **New methods** (before `SetPhaseDurations`):
   - `MatchService:RespawnNow(combatantId): (boolean, string?)` builds the facts from MatchService and
     RespawnService (phase, benched, held, spawning, respawn time, delay, server time), runs
     `RespawnNowRules.check`, and calls `RespawnService:SpawnNow` when allowed.
   - `MatchService:HandleRespawnNowRequest(player)` finds the player's combatant, pcalls `RespawnNow`,
     and logs refusals at debug level. Refusals are normal races, so they are not reported.

## `ServerStorage.Tests.Damage."NoClientDamage.spec"`

This is a reviewed exception to the "no client message looks like a combat result" word check. It is
pinned to the request's owner and to its empty payload type:

```lua
-- Reviewed client requests whose NAME contains a result word but that carry no result (name -> owner).
-- RequestRespawnNow (empty payload) only asks MatchService to start a respawn that is already pending,
-- once RespawnNowRules checked the timer from server state (PlayerConfig.Respawn.RespawnNow).
local REVIEWED_REQUESTS: { [string]: string } = { RequestRespawnNow = "MatchService" }
...
				if REVIEWED_REQUESTS[name] ~= nil then
					t.expect(definition.Owner).toBe(REVIEWED_REQUESTS[name])
					t.expect(definition.Payload).toBe("ClientReady")
					continue
				end
```

## `ServerStorage.Tests.QA.Integration."RemoteFuzz.spec"`

`TEMPLATES` gained `RequestRespawnNow = READY_SHAPE, -- refused: the Studio player is alive (no respawn pending)`.

## `StarterPlayer…UIController.HudTypes`

`Context` gained `RequestRespawnNow: (() -> ())?, -- the splatted screen's RESPAWN NOW (nil: not offered)`.

## `StarterPlayer…UIController.Hud`

1. **`Options`**: new optional callbacks `OnRespawnNow` and `OnCursorRequest(free)`.
2. **`Hud` type**:
   - new method `TryRespawnNow(self): boolean`
   - `_callbacks` holds the two new callbacks
   - new field `_cursorWanted`
3. **ctx**: `RequestRespawnNow = function() self._callbacks.OnRespawnNow() end`
4. **`SetDevice`**: also calls `Death:SetRespawnKey(Catalog.key(device, "Jump"))`.
5. **`TryRespawnNow`** returns `Death:TryRespawnNow(self._now)`.
6. **`Destroy`**: releases the cursor request and calls `Death:Destroy()`, since its guis sit next to
   the HUD's.
7. **`Step`**: after `stepTint`, calls `OnCursorRequest(self._visible and death:WantsCursor())` whenever
   that value changes.
8. **`Inspect`**: new field `Death = widgets.Death:Inspect()`.

## `StarterPlayer…UIController` (init)

1. **Header**: a note about the splatted screen.
2. **`Hud.new` options**:
   - `OnRespawnNow` fires `Net.Client.Fire("RequestRespawnNow", {})` inside a pcall, and is skipped
     while HudPreview is running
   - `OnCursorRequest(free)` calls `InputController:SetCursorFree("SplattedScreen", free)`
3. **Jump input**: `InputController.JumpPressed:Connect(function() hud:TryRespawnNow() end)`

## `StarterPlayer…Controllers.InputController`

1. **New additive API**: `InputController:SetCursorFree(reason, free)`, documented in the header.
   While any reason is set and the device is KeyboardMouse, Gameplay leaves the mouse free with the
   cursor shown, and mouse look pauses.
2. **State**: `local cursorReasons: { [string]: boolean } = {}`
3. **`onRenderStep`**:
   - `locked = playing and not cursorFree` decides MouseBehavior (LockCenter / Default) and the cursor icon
   - mouse delta is only read while locked

## Verification

- Edit-mode suite: 2634 passed, 0 failed, 69 skipped. The baseline was 2606 passed; the 28 new tests
  account for the difference.
- Viewport preview at 0.12 s, 0.45 s, 2.5 s, 5 s and during the respawn reveal. Results: flood, card,
  drips lengthening with round drops, RESPAWN NOW in own colour, and soft flood-panel edges.
- Playtest (Practice, TeamDeathmatch with bots):
  - Splatted by an enemy bot: blue ink, splat and badge from the killer's team; the button was orange,
    the player's team.
  - Mouse click on RESPAWN NOW 2.2 s after the splat: cursor free, label "RESPAWNING...", back in the
    game 2.3 s after the splat (3.1 s before the 5.5 s timer).
  - Space 3.7 s after the splat: back 1.7 s before the timer.
  - A click at 1.3 s, before arming, was ignored as designed.
  - When the splat happened as the match ended, no timer was published and the button stayed hidden.
  - No UIController warnings or errors.
