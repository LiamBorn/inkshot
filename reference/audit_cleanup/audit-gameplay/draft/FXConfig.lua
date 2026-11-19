--!strict
--[[
	FXConfig — visual feedback tuning for FXController (Chat 19): quality tiers (LOD), particle styles,
	effect recipes, camera shake and screen effects. Visual only: nothing here changes gameplay.

	Units: studs, seconds. Every texture is a built-in Roblox content file (rbxasset://textures/...),
	except Screen.SpeedLines.Image (an uploaded soft streak) and the CoinDrop images (uploaded
	2026-10-07: the user's coin art, a soft glow and a star flare; reference/coin_drop/art; 2026-10-08:
	the gold ground splat, reference/coin_assist/art).
	Reference: INKWAVE @ 53b9aa3 src/fx/fx.js (recipes), src/fx/fxHooks.js (who triggers what),
	src/fx/screenfx.js (screen effects), src/main.js:406-481 (event -> feedback).
	(VFX audit, 2026-10-09, the user: change every old VFX to the new style) Recipes draw their ink through `Ink`
	lines (InkLine: ProjectileRenderer's ink VFX, the commSplats2 pack look); their `Lines` keep soft mists only,
	and the coin drop's gold (reference/vfx_audit/CHANGES.md).
	(squid VFX, 2026-10-08, the user's reference video) FormSplash / DiveSplash: a burst of ink globs, pale swirl
	rings and bubbles on the squid's ink; SwimWake rings and globs on floor ink, WallWake the teardrops
	(reference/squid_vfx/CHANGES.md).
	(death goo, 2026-10-09, the user's death video) DeathBurst: the burst Part, goo strings (Ink Kind "Goo": a
	ShotVfxConfig.GooBursts preset), a ripple on the victim's floor or wall and a mist (reference/death_vfx/PLAN.md).
	(2026-11-02, FinalSettings: the PARTICLES setting, additive; reference/final_settings/build/systems) ParticleCaps.
	Owner: Chat 19.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

export type Tier = "Low" | "Medium" | "High"

export type TierParams = {
	CountScale: number, -- multiplies every particle count (at least 1 particle for a line that emits)
	EffectsPerFrame: number, -- non-critical effects started per frame (paint impacts, remote hits...)
	ImpactDistance: number, -- paint-impact effects further than this from the camera are skipped
	EffectDistance: number, -- other world effects further than this are skipped
	WakeDistance: number,
	MaxWakes: number, -- swimmers that get a wake at once (nearest first; the local player always)
	WakeRate: number, -- wake emissions per second at full swim speed
	FootstepDistance: number, -- remote footsteps within this distance are heard (0 = local only)
	MaxFootstepSources: number,
	GlowRate: number, -- special-ready sparkles per second per combatant (0 = off)
	MaxBanks: number, -- colour banks (one per ink colour) kept alive
	ScreenGrade: boolean, -- ColorCorrection pulses (hurt, GO, respawn, swim tint)
	Blur: boolean, -- explosion blur pulse
	MinQuality: number, -- recipes lines with a higher MinQuality are skipped (1 Low, 2 Medium, 3 High)
}

export type StyleSpec = {
	Texture: string,
	Size: { { number } }, -- NumberSequence keypoints { time, value }
	Transparency: { { number } },
	Squash: { { number } }?,
	Lifetime: { number }, -- { min, max }
	Acceleration: Vector3,
	Drag: number,
	LightEmission: number,
	LightInfluence: number,
	Brightness: number,
	Orientation: string, -- Enum.ParticleOrientation name
	ZOffset: number,
	RotSpeed: { number }?,
	Rotation: { number }?,
	WhiteMix: number, -- colour lerp toward white (0 = pure ink)
	FixedColor: Color3?, -- ignore the ink colour (sparks, wisps)
}

export type EmitLine = {
	Style: string,
	Count: number,
	Speed: { number }, -- { min, max } studs/s along the emission direction
	Spread: number, -- degrees around the emission direction
	Direction: string?, -- "Normal" (default), "Up", "Down", "Forward", "Back"
	Offset: number?, -- studs along the emission direction before emitting
	Ground: boolean?, -- emit at the ground below the effect position (raycast)
	MinQuality: number?, -- 1 Low (default), 2 Medium, 3 High
	CountPerRadius: number?, -- extra particles per stud of radius (paint impacts)
}

-- (VFX audit, 2026-10-09) A line of the new ink look (the user's commSplats2 pack), played through
-- ProjectileRenderer's ink VFX (ShotVfx) instead of FXController's particles. Placement as EmitLine.
export type InkLine = {
	Kind: string, -- "Set" (a ShotVfxConfig.Sets set), "Splat" (an impact), "Globs", "Ring", "Drip", "Goo" (death goo)
	Set: string?, -- Kind "Set"
	Scale: number?, -- bank scale of a set / size scale of globs and rings (x data.Scale)
	Size: number?, -- Kind "Splat": the PlayImpact size (paint radius, studs) ...
	SizePerRadius: number?, -- ... + this x data.Radius
	Body: boolean?, -- Kind "Splat": the burst instead of the surface splat
	Count: number?, -- Kind "Globs" / "Drip" (x the tier's CountScale)
	Speed: { number }?, -- Kind "Globs" / "Drip": studs/s
	Spread: number?, -- Kind "Globs": degrees around the direction
	Radius: number?, -- Kind "Ring": studs (x Scale)
	Width: number?, -- Kind "Drip"
	DripStyle: string?, -- Kind "Drip": ShotVfxConfig.DripStyles
	Land: boolean?, -- (squid) Kind "Globs": they end where they fall back through the surface they burst out of
	Chance: number?, -- (squid) the share of plays that draw this line (0..1; nil = every play)
	Preset: string?, -- (death goo) Kind "Goo": a ShotVfxConfig.GooBursts preset
	Direction: string?,
	Offset: number?,
	Ground: boolean?,
	MinQuality: number?,
}

export type Recipe = {
	Lines: { EmitLine },
	Ink: { InkLine }?, -- (VFX audit) the new ink look, played after Lines
	Critical: boolean?, -- ignores the per-frame budget (deaths, local events)
	Sound: string?, -- default AudioController cue played with the effect (data.Silent = true skips it)
	SoundVolume: number?,
	Shake: number?, -- CameraController:AddShake amount at the effect position
	Blur: number?, -- blur pulse strength (0..1) scaled by proximity
}

local TEX = {
	Circle = "rbxasset://textures/whiteCircle.png",
	Ring = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	Smoke = "rbxasset://textures/particles/smoke_main.dds",
	Sparkle = "rbxasset://textures/particles/sparkles_main.dds",
	Star = "rbxasset://textures/sparkle.png",
}

local GRAVITY = Vector3.new(0, -72, 0) -- droplets fall a bit faster than Workspace gravity reads on camera

return Immutable.deepFreeze({
	Textures = TEX,

	-- GraphicsQuality setting -> tier. "Auto" follows the player's Roblox graphics level
	-- (UserGameSettings.SavedQualityLevel 1..10; Automatic = Default).
	AutoQuality = { Default = "Medium", LowMax = 3, MediumMax = 7 },

	-- (2026-11-02, FinalSettings: the PARTICLES setting) Low / Medium cap these particle fields of the graphics tier at
	-- that tier's own values (the lower one wins, so the graphics tier still caps); High leaves the tier alone (today's
	-- look). Distances, budgets, footsteps, screen grade and blur stay on the graphics tier. The ink VFX
	-- (ProjectileRenderer's ShotVfx) take the lower of the two tiers (Quality.capTier).
	ParticleCaps = { "CountScale", "MaxBanks", "MinQuality", "GlowRate", "MaxWakes", "WakeRate" },

	Quality = {
		Low = {
			CountScale = 0.35,
			EffectsPerFrame = 4,
			ImpactDistance = 90,
			EffectDistance = 110,
			WakeDistance = 70,
			MaxWakes = 1,
			WakeRate = 8,
			FootstepDistance = 0,
			MaxFootstepSources = 1,
			GlowRate = 0,
			MaxBanks = 6, -- (audit 2026-11-12, client_gameplay#25) was 4: a team match already has 5 ink colours
			ScreenGrade = false,
			Blur = false,
			MinQuality = 1,
		},
		Medium = {
			CountScale = 0.65,
			EffectsPerFrame = 8,
			ImpactDistance = 130,
			EffectDistance = 150,
			WakeDistance = 110,
			MaxWakes = 3,
			WakeRate = 12,
			FootstepDistance = 56,
			MaxFootstepSources = 3,
			GlowRate = 2,
			MaxBanks = 6,
			ScreenGrade = true,
			Blur = false,
			MinQuality = 2,
		},
		High = {
			CountScale = 1,
			EffectsPerFrame = 14,
			ImpactDistance = 170,
			EffectDistance = 190,
			WakeDistance = 150,
			MaxWakes = 4,
			WakeRate = 16,
			FootstepDistance = 72,
			MaxFootstepSources = 4,
			GlowRate = 3,
			MaxBanks = 8,
			ScreenGrade = true,
			Blur = true,
			MinQuality = 3,
		},
	} :: { [string]: TierParams },

	-- Particle styles: one ParticleEmitter per style per ink colour (created on first use). Size,
	-- transparency and colour are per emitter (they apply to live particles), so they are fixed per
	-- style; speed, spread and direction are chosen per emission.
	Styles = {
		Droplet = {
			Texture = TEX.Circle,
			Size = { { 0, 0.36 }, { 0.65, 0.28 }, { 1, 0.06 } },
			Transparency = { { 0, 0 }, { 0.8, 0.08 }, { 1, 1 } },
			Squash = { { 0, 0.55 }, { 0.5, 0.25 }, { 1, 0 } },
			Lifetime = { 0.4, 0.75 },
			Acceleration = GRAVITY,
			Drag = 0.9,
			LightEmission = 0.12,
			LightInfluence = 0.7,
			Brightness = 1.15,
			Orientation = "VelocityParallel",
			ZOffset = 0.4,
			WhiteMix = 0,
		},
		Glob = {
			Texture = TEX.Circle,
			Size = { { 0, 0.7 }, { 0.7, 0.55 }, { 1, 0.12 } },
			Transparency = { { 0, 0 }, { 0.85, 0.05 }, { 1, 1 } },
			Squash = { { 0, 0.3 }, { 1, 0 } },
			Lifetime = { 0.6, 1.0 },
			Acceleration = GRAVITY,
			Drag = 0.6,
			LightEmission = 0.1,
			LightInfluence = 0.75,
			Brightness = 1.1,
			Orientation = "VelocityParallel",
			ZOffset = 0.3,
			WhiteMix = 0,
		},
		Splash = {
			Texture = TEX.Circle,
			Size = { { 0, 0.6 }, { 0.35, 1.5 }, { 1, 1.9 } },
			Transparency = { { 0, 0.25 }, { 0.4, 0.55 }, { 1, 1 } },
			Lifetime = { 0.13, 0.19 },
			Acceleration = Vector3.zero,
			Drag = 4,
			LightEmission = 0.15,
			LightInfluence = 0.6,
			Brightness = 1.2,
			Orientation = "FacingCamera",
			ZOffset = 0.2,
			WhiteMix = 0.05,
		},
		SplashLarge = {
			Texture = TEX.Circle,
			Size = { { 0, 1.1 }, { 0.35, 3 }, { 1, 3.6 } },
			Transparency = { { 0, 0.2 }, { 0.45, 0.5 }, { 1, 1 } },
			Lifetime = { 0.16, 0.24 },
			Acceleration = Vector3.zero,
			Drag = 4,
			LightEmission = 0.18,
			LightInfluence = 0.6,
			Brightness = 1.2,
			Orientation = "FacingCamera",
			ZOffset = 0.2,
			WhiteMix = 0.05,
		},
		Ring = {
			Texture = TEX.Ring,
			Size = { { 0, 0.6 }, { 1, 3.8 } },
			Transparency = { { 0, 0.15 }, { 0.6, 0.45 }, { 1, 1 } },
			Lifetime = { 0.32, 0.4 },
			Acceleration = Vector3.zero,
			Drag = 0,
			LightEmission = 0.3,
			LightInfluence = 0.5,
			Brightness = 1.3,
			Orientation = "VelocityPerpendicular",
			ZOffset = 0.1,
			WhiteMix = 0.15,
		},
		RingLarge = {
			Texture = TEX.Ring,
			Size = { { 0, 1.5 }, { 1, 11 } },
			Transparency = { { 0, 0.1 }, { 0.6, 0.4 }, { 1, 1 } },
			Lifetime = { 0.42, 0.5 },
			Acceleration = Vector3.zero,
			Drag = 0,
			LightEmission = 0.35,
			LightInfluence = 0.5,
			Brightness = 1.3,
			Orientation = "VelocityPerpendicular",
			ZOffset = 0.1,
			WhiteMix = 0.15,
		},
		Mist = {
			Texture = TEX.Smoke,
			Size = { { 0, 1.2 }, { 1, 3.6 } },
			Transparency = { { 0, 0.55 }, { 0.5, 0.7 }, { 1, 1 } },
			Lifetime = { 0.6, 0.95 },
			Acceleration = Vector3.new(0, 2.5, 0),
			Drag = 2,
			LightEmission = 0.1,
			LightInfluence = 0.8,
			Brightness = 1,
			Orientation = "FacingCamera",
			ZOffset = 0,
			RotSpeed = { -40, 40 },
			Rotation = { 0, 360 },
			WhiteMix = 0.4,
		},
		Sparkle = {
			Texture = TEX.Star,
			Size = { { 0, 0.55 }, { 0.5, 0.45 }, { 1, 0 } },
			Transparency = { { 0, 0 }, { 0.7, 0.1 }, { 1, 1 } },
			Lifetime = { 0.5, 0.9 },
			Acceleration = Vector3.new(0, 3, 0),
			Drag = 2.5,
			LightEmission = 1,
			LightInfluence = 0,
			Brightness = 2,
			Orientation = "FacingCamera",
			ZOffset = 0.6,
			RotSpeed = { -90, 90 },
			Rotation = { 0, 360 },
			WhiteMix = 0.45,
		},
		Flash = {
			Texture = TEX.Circle,
			Size = { { 0, 1 }, { 1, 3.4 } },
			Transparency = { { 0, 0.7 }, { 1, 1 } },
			Lifetime = { 0.08, 0.12 },
			Acceleration = Vector3.zero,
			Drag = 0,
			LightEmission = 0.6,
			LightInfluence = 0,
			Brightness = 1.5,
			Orientation = "FacingCamera",
			ZOffset = 1,
			WhiteMix = 0.35,
		},
		Spark = {
			Texture = TEX.Circle,
			Size = { { 0, 0.22 }, { 1, 0.04 } },
			Transparency = { { 0, 0 }, { 1, 0.6 } },
			Squash = { { 0, 1.6 }, { 1, 0.8 } },
			Lifetime = { 0.1, 0.2 },
			Acceleration = Vector3.zero,
			Drag = 3,
			LightEmission = 0.9,
			LightInfluence = 0,
			Brightness = 2,
			Orientation = "VelocityParallel",
			ZOffset = 1,
			WhiteMix = 0.6,
		},
		Bubble = {
			Texture = TEX.Circle,
			Size = { { 0, 0.16 }, { 0.8, 0.26 }, { 1, 0.3 } },
			Transparency = { { 0, 0.25 }, { 0.85, 0.3 }, { 1, 1 } },
			Lifetime = { 0.35, 0.6 },
			Acceleration = Vector3.new(0, 6, 0),
			Drag = 2,
			LightEmission = 0.25,
			LightInfluence = 0.6,
			Brightness = 1.3,
			Orientation = "FacingCamera",
			ZOffset = 0.3,
			WhiteMix = 0.3,
		},
		Wisp = {
			Texture = TEX.Smoke,
			Size = { { 0, 0.35 }, { 1, 1.1 } },
			Transparency = { { 0, 0.55 }, { 1, 1 } },
			Lifetime = { 0.35, 0.5 },
			Acceleration = Vector3.new(0, 2, 0),
			Drag = 3,
			LightEmission = 0,
			LightInfluence = 1,
			Brightness = 1,
			Orientation = "FacingCamera",
			ZOffset = 0.2,
			RotSpeed = { -60, 60 },
			Rotation = { 0, 360 },
			WhiteMix = 0,
			FixedColor = Color3.fromRGB(205, 208, 214),
		},
		-- (coin drop, 2026-10-07) the gold burst of a splat's coins and each coin's pickup: fixed gold,
		-- whatever the ink (FXController plays them in one gold bank). Their soft flashes are CoinDrop's
		-- own glow sprites (CoinDrop.Flare / CoinDrop.Pop), not particles.
		CoinSparkle = {
			Texture = TEX.Star,
			Size = { { 0, 0.75 }, { 0.5, 0.6 }, { 1, 0 } },
			Transparency = { { 0, 0 }, { 0.7, 0.1 }, { 1, 1 } },
			Lifetime = { 0.35, 0.7 },
			Acceleration = Vector3.new(0, -8, 0),
			Drag = 3.5,
			LightEmission = 0.6,
			LightInfluence = 0,
			Brightness = 1.4,
			Orientation = "FacingCamera",
			ZOffset = 0.8,
			RotSpeed = { -120, 120 },
			Rotation = { 0, 360 },
			WhiteMix = 0,
			FixedColor = Color3.fromRGB(255, 200, 60),
		},
		CoinStreak = {
			Texture = TEX.Circle,
			Size = { { 0, 0.3 }, { 1, 0.05 } },
			Transparency = { { 0, 0 }, { 0.7, 0.2 }, { 1, 1 } },
			Squash = { { 0, 2.4 }, { 1, 1.2 } },
			Lifetime = { 0.16, 0.3 },
			Acceleration = Vector3.zero,
			Drag = 5,
			LightEmission = 0.8,
			LightInfluence = 0,
			Brightness = 1.6,
			Orientation = "VelocityParallel",
			ZOffset = 1,
			WhiteMix = 0,
			FixedColor = Color3.fromRGB(255, 225, 120),
		},
		-- (2026-10-08) gold drops kicked up where a coin first splats on the ground
		CoinDroplet = {
			Texture = TEX.Circle,
			Size = { { 0, 0.32 }, { 0.65, 0.24 }, { 1, 0.05 } },
			Transparency = { { 0, 0 }, { 0.8, 0.1 }, { 1, 1 } },
			Squash = { { 0, 0.55 }, { 0.5, 0.25 }, { 1, 0 } },
			Lifetime = { 0.3, 0.5 },
			Acceleration = GRAVITY,
			Drag = 1,
			LightEmission = 0.3,
			LightInfluence = 0.4,
			Brightness = 1.3,
			Orientation = "VelocityParallel",
			ZOffset = 0.4,
			WhiteMix = 0,
			FixedColor = Color3.fromRGB(255, 190, 40),
		},
	} :: { [string]: StyleSpec },

	--[[
		Effect recipes (FXController:Play names). Directions: "Normal" = the effect's normal (paint
		impacts) or up, "Forward" = data.Direction, "Back" = -data.Direction, "Up"/"Down" = world.
	]]
	Recipes = {
		-- A confirmed (or predicted) paint splat hitting a surface. Counts grow with the splat radius.
		-- (shot VFX, 2026-10-08) a shot's splash is ProjectileRenderer's now (the user's commSplats2 pack: splat,
		-- teardrops, ink globs, the moment the round lands, ShotVfxConfig); the confirmed paint only adds a soft
		-- puff (the reference video's mist) and its sound
		PaintImpact = {
			Lines = {
				{ Style = "Mist", Count = 1, Speed = { 1, 2 }, Spread = 30, Offset = 0.4, MinQuality = 2 },
			},
		},
		-- (VFX audit, 2026-10-09) every ink moment below plays the new ink look (the user's commSplats2 pack through
		-- ProjectileRenderer / ShotVfx: `Ink` lines, ShotVfxConfig.Sets); `Lines` keep only soft mists. A big splat
		-- (bombs, specials, rockets, full-charge charger ends): the pack's big splat; one already drawn there by the
		-- renderer (a bomb's / special's own) is not drawn twice (ProjectileRenderer dedupes big impacts)
		PaintImpactBig = {
			Lines = {
				{ Style = "Mist", Count = 1, Speed = { 1, 2 }, Spread = 40, MinQuality = 2 },
			},
			Ink = {
				{ Kind = "Splat", Size = 0, SizePerRadius = 1 },
			},
		},
		-- Ink smacking a body (every hit near the camera; attacker's colour): the burst's small splat + teardrops.
		HitSplash = {
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "Hit", Scale = 0.4, Direction = "Forward" },
			},
		},
		-- The local player's confirmed hit (CombatFeedback) at the hit point: the pack's glowing sparks + teardrops.
		HitSpark = {
			Critical = true,
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "Sparks", Scale = 0.62, Direction = "Back" },
				{ Kind = "Set", Set = "Drops", Scale = 0.4, Direction = "Back" },
			},
		},
		-- Hit on a protected target (CombatFeedback.Blocked): the same sparks in dull grey (data.Color), no ink.
		ImmuneSpark = {
			Critical = true,
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "Sparks", Scale = 0.62, Direction = "Back" },
			},
		},
		-- A character bursting into ink (CharacterVisualController.Burst, after its swell; since 2026-10-09 the user's
		-- death video, reference/death_vfx/PLAN.md): the burst Part at full size (swirl, splat, sparks, specks) at the
		-- chest, goo strings flying out of the body (ShotVfxConfig.GooBursts.Death: head globs with the ink trail, beads
		-- strung out behind, slowing and hanging; in the killer's ink, a third in the victim's own), a swirl ripple on
		-- the floor or wall the victim was on and a soft mist. FXController.playDeathBurst passes that surface
		-- (GroundAt / Normal, or Airborne), the victim's ink (AltColor) and, for the victim's own view, CameraSafe.
		DeathBurst = {
			Critical = true,
			Sound = "SplatBig",
			SoundVolume = 1,
			Lines = {
				{ Style = "Mist", Count = 5, Speed = { 2, 6 }, Spread = 80, Direction = "Up", MinQuality = 2 },
			},
			Ink = {
				{ Kind = "Set", Set = "Body", Scale = 1.8, Direction = "Up" },
				{ Kind = "Goo", Preset = "Death" },
				{ Kind = "Set", Set = "JumpRipple", Scale = 1.8, Ground = true, Offset = 0.08 },
			},
		},
		-- (squid VFX, 2026-10-08, the user's reference video) Into squid form (FormSplash; back to kid form x0.6) and into
		-- / out of own ink (DiveSplash; out x0.7): a crown of ink-mesh globs bursting out of the ink and falling back in,
		-- two pale swirl rings on it and little bubble rings popping. FXController plays both on the ink under the squid,
		-- or on the wall it swims on (PlayOptions.Surface; the lines face that surface's normal).
		FormSplash = {
			Lines = {},
			Ink = {
				{ Kind = "Globs", Count = 22, Speed = { 10, 16 }, Spread = 50, Scale = 1.3, Ground = true, Land = true },
				{ Kind = "Set", Set = "DiveRipple", Scale = 0.62, Ground = true, Offset = 0.08 },
				{ Kind = "Set", Set = "DiveRipple", Scale = 1.1, Ground = true, Offset = 0.08, MinQuality = 2 },
				{ Kind = "Set", Set = "Bubbles", Scale = 1.1, Ground = true, Offset = 0.2, MinQuality = 2 },
			},
		},
		DiveSplash = {
			Lines = {},
			Ink = {
				{ Kind = "Globs", Count = 22, Speed = { 10, 16 }, Spread = 50, Scale = 1.3, Ground = true, Land = true },
				{ Kind = "Set", Set = "DiveRipple", Scale = 0.62, Ground = true, Offset = 0.08 },
				{ Kind = "Set", Set = "DiveRipple", Scale = 1.1, Ground = true, Offset = 0.08, MinQuality = 2 },
				{ Kind = "Set", Set = "Bubbles", Scale = 1.1, Ground = true, Offset = 0.2, MinQuality = 2 },
			},
		},
		-- Respawn pop on the spawn pad under the dropping character (AnimationEvent "Spawned" after a death): a big
		-- swirl ripple, a splash up and shiny specks.
		RespawnPop = {
			Critical = true,
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "JumpRipple", Scale = 1.8, Direction = "Up", Ground = true },
				{ Kind = "Set", Set = "Muzzle", Scale = 1.1, Direction = "Up", Ground = true },
				{ Kind = "Set", Set = "Glint", Scale = 1.1, Direction = "Up", Ground = true, MinQuality = 2 },
			},
		},
		-- SpecialReady false -> true on a combatant record: shiny specks + a swirl ripple.
		SpecialReady = {
			Critical = true,
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "Glint", Scale = 1.1, Direction = "Up" },
				{ Kind = "Set", Set = "JumpRipple", Scale = 1.1, Direction = "Up", Ground = true },
			},
		},
		-- Trickle while a combatant's special is ready (per-frame, rate = tier GlowRate): a rising speck.
		SpecialGlow = {
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "Shimmer", Scale = 1.1, Direction = "Up" },
			},
		},
		-- Swim wake (FXController picks one). On floor ink (squid VFX, 2026-10-08, the reference video): now and then a
		-- pale swirl ring on the ink and a little ink glob hopping out behind the squid.
		SwimWake = {
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "DiveRipple", Scale = 0.4, Ground = true, Offset = 0.08, Chance = 0.3 },
				{ Kind = "Globs", Count = 1, Speed = { 4, 8 }, Spread = 45, Scale = 0.8, Ground = true, Land = true, Chance = 0.4 },
			},
		},
		-- Wall-swim wake: little teardrops kicked up behind the squid.
		WallWake = {
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "Wake", Scale = 1.1, Direction = "Back" },
			},
		},
		WallDrip = {
			Lines = {},
			Ink = {
				{ Kind = "Drip", Count = 1, Width = 0.6, Speed = { 1, 3 }, Direction = "Down" },
			},
		},
		-- The kid comes up wet: ink-mesh drips (the rounds' drips).
		InkDrip = {
			Lines = {},
			Ink = {
				{ Kind = "Drip", Count = 1, Width = 0.6, Speed = { 0.5, 2 }, Direction = "Down" },
			},
		},
		LandSplash = {
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "Drops", Scale = 0.4, Direction = "Up", Ground = true },
				{ Kind = "Set", Set = "JumpRipple", Scale = 0.62, Direction = "Up", Ground = true },
			},
		},
		JumpSplash = {
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "Drops", Scale = 0.4, Direction = "Up", Ground = true },
			},
		},
		-- Bombs, slams (Chat 11 / 12): data { Position, Color, Radius? }. The ink itself (the pack's big splat, the
		-- slam's glob ring and swirl ripple) is drawn by SubSpecialController's BombVisuals / SpecialVisuals; this
		-- keeps the sound, the shake, the blur and a soft mist.
		Explosion = {
			Critical = true,
			Sound = "BombExplode",
			Shake = 0.6,
			Blur = 0.8,
			Lines = {
				{ Style = "Mist", Count = 4, Speed = { 2, 6 }, Spread = 90, Direction = "Up", MinQuality = 2 },
			},
		},
		-- Weapon muzzle puff (Chat 07 / 12): data { Position, Direction, Color }. The splash itself is the renderer's
		-- (ShotVfx Muzzle, for every round it spawns); this keeps a soft mist on High.
		MuzzleSplash = {
			Lines = {
				{ Style = "Mist", Count = 1, Speed = { 1, 2 }, Spread = 20, Direction = "Forward", MinQuality = 3 },
			},
		},
		-- Empty trigger (Chat 07): a dry sputter of grey teardrops at the muzzle + the EmptyClick cue.
		DryFire = {
			Critical = true,
			Sound = "EmptyClick",
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "Sputter", Scale = 0.4, Direction = "Forward" },
			},
		},
		-- Super Jump launch / landing (Chat 13): data { Position, Color }. (teleport, 2026-10-09) the ink itself (the
		-- pack's splash, swirl ripple and ink globs, the flight trail, the landing marker) is drawn by MapController's
		-- JumpMarkers through ProjectileRenderer's ink VFX; these keep the sounds, the shake and a soft puff.
		SuperJumpLaunch = {
			Critical = true,
			Sound = "SuperJump",
			Lines = {
				{ Style = "Mist", Count = 2, Speed = { 2, 4 }, Spread = 60, Direction = "Up", MinQuality = 2 },
			},
		},
		SuperJumpLand = {
			Critical = true,
			Sound = "SuperJumpLand",
			Shake = 0.35,
			Lines = {
				{ Style = "Mist", Count = 3, Speed = { 2, 6 }, Spread = 80, Direction = "Up", MinQuality = 2 },
			},
		},
		-- (coin drop, 2026-10-07) my splat: the gold pop the coins burst out of (CoinDrop flies the coins).
		CoinBurst = {
			Critical = true,
			Lines = {
				{ Style = "CoinStreak", Count = 14, Speed = { 30, 52 }, Spread = 180, Direction = "Up" },
				{ Style = "CoinSparkle", Count = 16, Speed = { 8, 22 }, Spread = 180, Direction = "Up" },
			},
		},
		-- (coin drop) one coin reaching the killer's body.
		CoinPickup = {
			Critical = true,
			Lines = {
				{ Style = "CoinSparkle", Count = 6, Speed = { 5, 12 }, Spread = 180, Direction = "Up" },
			},
		},
		-- (2026-10-08) a coin's first landing: a few gold drops off its ground splat (data.Normal = the surface).
		CoinSplat = {
			Critical = true,
			Lines = {
				{ Style = "CoinDroplet", Count = 4, Speed = { 6, 12 }, Spread = 70 },
			},
		},
	} :: { [string]: Recipe },

	-- Paint impacts (PaintController.RecordApplied): radius classes and filters.
	Impacts = {
		MinRadius = 0.9, -- smaller records get no impact effect
		-- round unstretched records below this are trail drips / falling drops (WeaponConfig TrailRadius x
		-- jitter <= 2.4): painted, but no splash or sound (INKWAVE: drops only ripple the ink)
		TrailMaxRadius = 2.5,
		BigRadius = 4, -- at or above: PaintImpactBig + SplatBig
		WallNormalY = 0.5, -- |normal.Y| below this = a wall (InkHitWall)
		SoundMinGap = 0.03,
		PredictedWindow = 0.6, -- a confirmed record near a predicted impact within this is skipped
		PredictedRadius = 3,
		BurstWindow = 0.6, -- records near a death burst within this play no effect of their own
		BurstRadius = 10,
		SmallVolume = 0.8, -- AudioController volume of SplatSmall
		WallVolume = 0.6,
		BigVolume = 0.8,
	},

	-- Body hits seen on combatant records (HP drops) and CombatFeedback.
	Hits = {
		MinInterval = 0.05, -- per victim (INKWAVE fxHooks._hit)
		FeedbackSuppress = 0.3, -- after a CombatFeedback for a victim, its HP drop adds no second splash
		FeedbackWait = 0.08, -- an HP drop waits this long for the CombatFeedback of the same hit
		-- HP drops that are not hits: enemy-ink damage publishes ~2 HP every 0.1 s (20 HP/s), so small
		-- drops, and anything up to EnemyInkTick while standing in enemy ink, get no splash.
		MinHpDrop = 6,
		EnemyInkTick = 12,
		BodyVolumeBase = 0.4, -- INKWAVE weapons.js: 0.4 + min(0.45, damage / 260)
		BodyVolumePerDamage = 1 / 260,
		BodyVolumeMax = 0.45,
		HeavyDamage = 60, -- pitch 0.8 at or above, else 1.05
		HeavyPitch = 0.8,
		LightPitch = 1.05,
	},

	-- Deaths: the burst waits this long for CharacterVisualController.Burst, then uses the event position.
	Deaths = {
		BurstWait = 0.35,
		EventWindow = 1.5, -- a Burst up to this long after the elimination uses the killer's colour
		BurstDeferral = 0.25, -- a Burst before its elimination event waits this long for the colour
	},

	-- Camera shake (CameraController:AddShake scales it by the CameraShake setting).
	Shake = {
		HeavyHitDamage = 40, -- INKWAVE main.js:427: only heavy hits move the camera
		HeavyHitOffset = 30, -- amount = clamp((damage - offset) / divisor, 0, max)
		HeavyHitDivisor = 220,
		HeavyHitMax = 0.4,
		Splatted = 0.25,
		KillPunch = 1.4, -- FOV kick (INKWAVE kick units) on a local kill, scaled by CameraShake
		HitPunch = -0.6, -- heavy hit taken
		GoPunch = 1.0,
		PunchTime = 0.09, -- seconds before the punch is released
	},

	-- Screen effects (client ScreenGui + camera post effects), all visual only.
	Screen = {
		DisplayOrder = 3, -- below the HUD (InkHudFx 4, InkHud 6)
		KillFlash = { Peak = 0.5, Attack = 0.04, Decay = 0.45, Thickness = 0.16 },
		HurtPulse = { Contrast = 0.12, Decay = 0.25 },
		GoPop = { Saturation = 0.3, Decay = 0.6 },
		RespawnPop = { Brightness = 0.12, Saturation = 0.15, Decay = 0.45 },
		SwimTint = { Mix = 0.14, Saturation = 0.08, Rate = 7 },
		Blur = { Size = 10, Decay = 0.35, Radius = 40 }, -- blur scaled by 1 - distance / Radius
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
	},

	-- Kid footsteps (cadence from Shared/Characters/Gait: two steps per gait cycle). Volume
	-- (INKWAVE main.js): (local 0.7 | remote 0.45) * min(1, 0.45 + speed / 8 m/s) = speed / 32 studs/s.
	Footsteps = {
		MinSpeed = 3, -- studs/s
		LocalVolume = 0.7,
		RemoteVolume = 0.45,
		VolumeBase = 0.45,
		SpeedDivisor = 32,
	},

	-- Local loops (INKWAVE main.js _updateLocalLoops): swim / climb / enemy-ink sizzle.
	Loops = {
		Attack = 10, -- volume smoothing rates (per second)
		Release = 7,
		SwimMinSpeed = 2, -- studs/s
		SwimFullSpeed = 47.2, -- PlayerConfig swim speed
		SwimVolume = 0.6,
		SwimVolumeMin = 0.08,
		-- INKWAVE drives synthesised loops with pitch 0.6..1.6; a sample only bends +-15 % before it
		-- sounds sped up, so the range is compressed.
		SwimPitchMin = 0.85,
		SwimPitchRange = 0.3,
		ClimbVolume = 0.5,
		ClimbFullSpeed = 30,
		SizzleVolume = 0.45,
	},

	--[[
		(coin drop, 2026-10-07) The coins a splat drops for the KILLER (FXController/CoinDrop), after the
		user's reference video (reference/coin_drop/CHANGES.md): they burst out of the victim's chest in
		arcs with gold trails, splat gold on the ground where they land (2026-10-08), bounce, hover over the
		ground, and fly into the killer once it comes within MagnetRadius (or by themselves after Linger
		seconds). (2026-10-08) An assist drops coins for the assister too. Visual only: they stand for the
		coins the server pays at the end of the match (Shared/Modes/KillRewards: a splat's PerSplat + head-hit
		bonus, an assist's PerAssist; reference/coin_assist/CHANGES.md).
	]]
	CoinDrop = {
		Image = "rbxassetid://98665039163413", -- the user's coin art (cropped square, 256 px)
		GlowImage = "rbxassetid://133418377138852", -- soft white radial glow (tinted)
		Size = 2, -- coin height, studs (a camera-facing sprite)
		GlowSize = 4.2, -- the glow behind it
		GlowColor = Color3.fromRGB(255, 196, 60),
		GlowTransparency = 0.45,
		GlowPulse = 0.12, -- +- transparency while resting
		MaxDistance = 400, -- sprites further than this from the camera are not drawn
		-- (2026-10-08, user request: "add more coins") two pieces per coin earned: a splat (5) drops 10, a
		-- head-hit splat (8) 16, an assist (3) 6
		CoinsPerPiece = 0.5,
		MaxPieces = 24,
		MaxLive = 96, -- more than this: the oldest fly in now
		OriginLift = 2.6, -- the burst sits this far above the ground under the victim
		Launch = {
			Up = { 20, 27 }, -- studs/s
			Out = { 5, 10 },
			Jitter = 0.35, -- +- fraction of a coin's angle slot
			Stagger = 0.018, -- seconds between two coins leaving the burst
			-- (2026-10-08, user request: "bonus coins for headshot and dominating kills") the pieces a splat's
			-- Headshot / Dominating bonus earns leave as a second fountain Delay s after the last ordinary one:
			-- launched faster up (UpScale) and a little less out, drawn Scale x bigger, with their own flare and
			-- a CoinBurst sparkle Sparkle x as dense
			Bonus = { Delay = 0.12, UpScale = 1.3, OutScale = 0.75, Scale = 1.2, Sparkle = 1.4 },
		},
		Gravity = 68,
		Radius = 0.9, -- about the sprite's half height: its bottom touches the floor
		Bounce = 0.32, -- vertical speed kept by a bounce
		BounceFriction = 0.55, -- horizontal speed kept by a bounce
		MinBounce = 4, -- a bounce slower than this settles
		MaxBounces = 2,
		WallKeep = 0.5, -- speed kept off a wall
		RestHeight = 1.4, -- the resting coin's centre above the ground
		HoverDrop = 2, -- no ground under the splat (sea): the coins hover this far below the burst
		MaxFall = 40, -- below the splat's ground: fallen off the map (fly in or fade)
		Bob = { Amplitude = 0.2, Rate = 0.6, Settle = 8 }, -- studs, cycles/s, settle rate (1/s)
		Spin = {
			Flying = 2.2, -- revolutions/s
			Resting = 0.6,
			Homing = 3,
			MinWidth = 0.12, -- the sprite's narrowest width (edge-on), fraction of its height
			BackTint = Color3.fromRGB(235, 200, 140), -- the back half of a turn reads a little darker
		},
		Trail = {
			Width = 0.75,
			Lifetime = 0.3,
			HomeWidth = 0.95, -- flying in: a wider, snappier streak
			HomeLifetime = 0.22,
			LightEmission = 0.3, -- (playtest) brighter values washed the streak out to white
			Brightness = 1,
			Color = {
				{ 0, Color3.fromRGB(255, 225, 110) },
				{ 0.5, Color3.fromRGB(255, 185, 50) },
				{ 1, Color3.fromRGB(255, 135, 25) },
			},
			Transparency = { { 0, 0.15 }, { 0.6, 0.55 }, { 1, 1 } },
			WidthScale = { { 0, 1 }, { 1, 0 } },
		},
		PickupDelay = 0.5, -- seconds after its launch before a coin may be pulled in
		MagnetRadius = 16, -- studs from the killer's body
		Linger = 8, -- seconds before an unfetched coin flies in by itself
		MaxFlight = 4, -- a coin still airborne this long after Linger is forced in
		AutoCollectRange = 220, -- a lingering coin further than this from the killer fades instead
		FadeTime = 0.4,
		Home = {
			Hop = 9, -- studs/s up when the pull starts
			Carry = 0.3, -- fraction of the horizontal speed kept into the hop
			HopTime = 0.1,
			Speed = 20, -- studs/s after the hop, then accelerating
			Accel = 200,
			MaxSpeed = 120,
			Turn = 12, -- steering rate (1/s)
			CollectRadius = 2,
			MaxTime = 1.5, -- collected by then whatever happens
			Stagger = 0.045, -- seconds between coins starting to fly in together
		},
		Flare = {
			Image = "rbxassetid://83285257564636", -- white four-point star flare
			Size = 7, -- studs at full size
			Start = 0.15, -- fraction of Size at the pop
			Grow = 0.12, -- seconds to full size (ease-out)
			Hold = 0.1, -- seconds before it fades
			Time = 0.42,
			Turn = 25, -- degrees over its life
			Color = Color3.fromRGB(255, 236, 160),
			GlowColor = Color3.fromRGB(255, 190, 60),
			GlowStart = 0.2,
			GlowEnd = 0.85,
			GlowTransparency = 0.25,
		},
		-- the small flash where a coin reaches the killer (same sprites as Flare)
		Pop = {
			Size = 3.4,
			Start = 0.3,
			Grow = 0.07,
			Hold = 0.05,
			Time = 0.24,
			Turn = 40,
			Color = Color3.fromRGB(255, 240, 180),
			GlowColor = Color3.fromRGB(255, 200, 70),
			GlowStart = 0.35,
			GlowEnd = 1,
			GlowTransparency = 0.3,
		},
		-- (2026-10-08, user request: "coins that splat on the ground") a coin's first landing leaves a gold
		-- splat decal flat on the surface: it pops in (Start -> 1 of Size, with a little overshoot), holds, fades
		Splat = {
			Image = "rbxassetid://135464562884449", -- gold ink splat (reference/coin_assist/art)
			Size = { 2.8, 3.6 }, -- studs across, random per splat (playtest: 2.2-3 read small on team ink)
			Start = 0.25,
			Grow = 0.12,
			Hold = 1.6,
			Fade = 0.9,
			Lift = 0.04, -- above the surface (no z-fighting with the ink)
			Thickness = 0.05,
			MaxLive = 60, -- more than this: the oldest go
		},
		-- every impact squashes the coin: wider and flatter, back over Time
		Squash = { Time = 0.16, Wide = 0.45, Flat = 0.4 },
		SplatVolume = 0.3, -- the SplatSmall cue at a coin's first landing (positional)
		ParticleColor = Color3.fromRGB(255, 205, 80), -- the gold bank of CoinBurst / CoinPickup / CoinSplat
		Sound = {
			-- (2026-10-08, user request: "make the coin pickup play a sound") its own coin pickup cue (AudioConfig
			-- CoinPickup, a bright 0.5 s coin sound); it was the results screen's quiet coin tick (XpTick)
			Cue = "CoinPickup",
			Volume = 0.9,
			PitchStep = 0.06, -- each coin of a quick run ticks a little higher
			PitchMax = 1.6,
			ChainGap = 0.6, -- seconds without a pickup that end a run
		},
	},

	-- Neutral / fallback colours.
	Colors = {
		Neutral = Color3.fromRGB(236, 240, 245),
		Immune = Color3.fromRGB(176, 186, 198),
	},
})
