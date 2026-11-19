# Squid-mode speed lines — WIP place changes (2026-10-01)

Port of INKWAVE's swim "speed streaks" (`src/fx/screenfx.js`, `uSpeed`) into the WIP place
(group "NightKillerYT X LiamBorn"). Edited directly in Studio; if the place's scripts are synced from
another source tree, apply the same changes there or the next sync will overwrite them.

## New files

| Place path | Local copy |
|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.FXController.SpeedLines` (ModuleScript) | `SpeedLines.lua` |
| `ServerStorage.Tests.AudioFX."SpeedLines.spec"` (ModuleScript) | `SpeedLines.spec.lua` |
| Image `rbxassetid://84185074145202` (soft tapered streak, 512×48) | `SpeedLine.png` |

## `ReplicatedStorage.Shared.Config.FXConfig`

Header line:

```lua
	Units: studs, seconds. Every texture is a built-in Roblox content file (rbxasset://textures/...),
	except Screen.SpeedLines.Image (an uploaded soft streak).
```

Added to `Screen` after `Blur`:

```lua
		-- Swim speed lines (INKWAVE screenfx.js "speed streaks"; FXController/SpeedLines). Radii are in
		-- screen heights from the centre: the lines fade in from InnerRadius to OuterRadius, so they
		-- gather at the sides and corners. Strength = clamp((speed - MinSpeed) / (FullSpeed - MinSpeed))
		-- * Peak while the local squid swims in its ink, drawn with alpha strength * Gain.
		SpeedLines = {
			DisplayOrder = 2, -- below the kill flash (3) and the HUD (4, 6)
			Image = "rbxassetid://84185074145202", -- soft tapered white streak, inner end on the left
			BaseLanes = 96, -- INKWAVE lane count (sets the line width)
			Lanes = { Low = 48, Medium = 96, High = 96 }, -- lanes per quality tier (about half are lit)
			LaneCut = 0.5, -- lanes whose hash is below this stay dark (INKWAVE step(0.5, h))
			Seed = 7,
			MaxLines = 160,
			MinSpeed = 26, -- studs/s (INKWAVE 6.5 m/s)
			FullSpeed = 47.2, -- studs/s: PlayerConfig swim top speed (INKWAVE 11.8 m/s)
			Peak = 0.55,
			Gain = 1.5, -- INKWAVE 1.3 is additive light; GUI blending needs a little more to read as bright
			Rise = 5, -- envelope easing rates (per second)
			Fall = 3,
			InnerRadius = 0.42,
			OuterRadius = 1.0,
			DashLength = 0.55, -- fraction of a lane period that is a dash
			Width = 1.6, -- line thickness multiplier (the image tapers its tips, INKWAVE's lanes do not)
			WhiteMix = 0.7, -- tint = local ink mixed toward white (INKWAVE 0.6, then added as light)
			EnterBurst = 0.4, -- whoosh when turning into a squid (0 = off)
			EnterBurstTime = 0.45, -- seconds
			EnterBurstSpeed = 24, -- studs/s (kid run top speed): full whoosh at a run, half when standing
		},
```

## `StarterPlayer.StarterPlayerScripts.Client.Controllers.FXController`

1. Header, MovementController line: `sizzle loops and the submerged tint` →
   `sizzle loops, the submerged tint and the swim speed lines (SpeedLines; FormChanged -> Squid adds a short burst)`;
   DevBridge command list gains `"SpeedLines"`.
2. `local SpeedLines = require(script.SpeedLines)` after the ScreenFx require.
3. `local speedLines: SpeedLines.SpeedLines? = nil` after `local screen ...`.
4. `onLocalFormChanged`: after the `started` check —
   ```lua
   	if form == "Squid" and speedLines then
   		(speedLines :: SpeedLines.SpeedLines):Burst()
   	end
   ```
5. `onMatchState`: `speedLines:Reset()` on the Intro / Loading phases (next to `screen:Reset()`).
6. `updateLocal`: after the `SetSwim` call —
   ```lua
   	if speedLines then
   		-- Swim speed lines: horizontal speed in floor ink (INKWAVE), the full speed on walls (wall
   		-- swimming is mostly vertical); scaled by the CameraShake setting like INKWAVE's streaks.
   		local info = CharacterState.GetInfo(state)
   		local speed = if info.Speed == "WallSwim" then velocity.Magnitude else Vector3.new(velocity.X, 0, velocity.Z).Magnitude
   		local lines = speedLines :: SpeedLines.SpeedLines
   		lines:SetScale(settingNumber("CameraShake", 1))
   		lines:SetMotion(alive and info.Submerged, speed, localColor())
   	end
   ```
7. `onHeartbeat`: `speedLines:Step(dt)` after `screen:Step(dt)`.
8. `applyTier`: `speedLines:SetTier(tier)` after `screen:SetQuality(...)`.
9. `countInstances`: also counts the `InkFxSpeedLines` gui.
10. DevBridge: `"SpeedLines"` command — a number holds the lines at that strength (0.55 = full swim
    speed), `false` releases, no argument reads `GetState()` (Studio only).
11. `Start`: `SpeedLines.new(playerGui)` next to `ScreenFx.new(playerGui)`, destroyed by the maid.

## Verification

- `TestRunner.Run({ Filter = "SpeedLines" })`: 10 passed. Full edit-mode suite: 2606 passed, 0 failed, 69 skipped.
- Playtest (Practice): diving into own ink and swimming at speed → state SquidSwimming, 46 lines,
  peak alpha 0.77, gathered at the sides and corners; dry squid → no lines; no FXController warnings.
