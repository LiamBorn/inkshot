--!strict
--[[
	ShotVfxConfig — the ink shot look (2026-10-08, the user's request): the trail every ink round draws, the
	ink-mesh drips it sheds, and the impact VFX where it lands. Visual only (client): nothing here changes
	where a shot goes, what it paints or what it hits.

	Source: the user's VFX pack commSplats2.rbxm (WIP place, ServerStorage.Model; in Workspace until 2026-10-08),
	values copied exactly (green variant; the colour is the shooter's ink at run time):
	  * "TrailUno"  -> Trail (two widths, 0.38 and 0.652 studs, their WidthScale curves)
	  * "ChocoVFX"  -> the ground splat: a splat flipbook lying on the surface + the same flipbook facing
	                   the camera + "PuddleDrops" (6 teardrops)
	  * the floating Part -> the burst: "Meh32" swirl ring + "SparksLinger" + "specs233" + a smaller splat
	                   flipbook (played for rounds that hit a body)
	Emit counts are the pack's EmitCount attributes (EmitDelay / EmitDuration were all 0).
	Reference video (Screen Recording 2026-10-03 at 1.07.51 PM): small glossy ink blobs that drop ink as
	they fly, glossy splats with a soft puff where they land.

	Two pack textures can't be loaded by the group's game at all ("no permission to load asset" for
	109217745540546, the splat flipbook by purpl3_dev, and 7922645282, "glowspark" by rider286; Studio only
	showed them from its cache). Since 2026-10-08 (user: "bring back the impact like the video") the game uses
	copies of the ORIGINAL files (public on Roblox's asset delivery; reference/shot_vfx/pack/original),
	uploaded to the game's account like its other images. ShotVfx still preloads them and swaps a texture that
	fails for its Fallbacks entry.
	(teleport, 2026-10-09) Super Jump ink: the jumper's flight trail and goo, the public landing marker, the launch
	and the landing splash (SuperJump, Fields, DripStyles, the TrailDrops / SwirlFlat / RiseDrops / RiseSpecs emitters;
	reference/teleport_vfx/CHANGES.md).
	(VFX audit, 2026-10-09) the rest of the game's ink moments use the same look (FXController recipes' Ink lines:
	Sets Hit / Sparks / Drops / Glint / Shimmer / Wake / Sputter, WakeDrops; the Tempest's RainDrops; the slam's
	swirl ripple, Slam; big-impact Dedupe; reference/vfx_audit/CHANGES.md).
	(paint match, 2026-10-09) every ink colour is drawn like the ground paint renders (PaintLook; reference/vfx_color).
	(squid, 2026-10-08) entering squid mode, diving, popping out and swimming: SwirlSheen / InkBubbles, the
	DiveRipple / Bubbles sets, Sheen (reference/squid_vfx/CHANGES.md).
	(death goo, 2026-10-09) GooBursts (strings of ink-mesh globs led by heads with the ink trail: deaths), the Goo
	trail, the tiers' Goo counts (reference/death_vfx/PLAN.md).
	(muzzle shot, 2026-10-11) every gun's shot plays a small muzzle shot on the shooter's visible barrel, made of the
	same pieces: the splat flipbook as a quick flash, the teardrops as spikes, the swirl ring, a streak in the trail's look,
	ink-mesh globs and drips (MuzzleShot, the MuzzleFlash / MuzzleSpikes / MuzzleRing emitters, Sets.MuzzleShot,
	DripStyles.Muzzle, each tier's MuzzleShot; reference/muzzle_vfx/CHANGES.md).
	Owner: shot VFX (reference/shot_vfx/CHANGES.md).
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

-- { time, value } or { time, value, envelope } (NumberSequence keypoints).
export type Points = { { number } }

export type EmitterSpec = {
	Texture: string,
	Size: Points,
	Transparency: Points,
	Squash: Points?,
	Lifetime: { number }, -- { min, max }
	Speed: { number },
	SpreadAngle: { number },
	Rotation: { number },
	RotSpeed: { number },
	Acceleration: Vector3,
	Drag: number,
	LightEmission: number,
	LightInfluence: number,
	Brightness: number,
	ZOffset: number,
	EmissionDirection: string, -- Enum.NormalId name
	Orientation: string, -- Enum.ParticleOrientation name
	Flipbook: { Layout: string, Mode: string, Framerate: number }?,
	EmitCount: number, -- the pack's EmitCount
	SpeedScales: boolean?, -- emit speed grows with the impact's size (sprays); off for the still splats
	Sheen: number?, -- (squid) mix of the paint tint toward white (0..1): pale highlights on a squid's own ink
}

export type FallbackSpec = {
	Texture: string,
	SizeScale: number?, -- a whole image is bigger than the flipbook's drawing inside its frame
	Transparency: Points?, -- a still image fades instead of breaking up frame by frame
	Brightness: number?,
}

export type TierSpec = {
	CountScale: number, -- particle counts (at least 1 for an emitter that emits)
	MaxDistance: number, -- studs from the camera: impacts further away play nothing
	MaxImpactsPerFrame: number, -- full impacts per frame; more only lay their flat splat
	Blobs: number, -- ink-mesh globs per shot impact (big impacts x Big.BlobScale)
	Drips: boolean, -- rounds shed falling ink-mesh drips
	DripDistance: number, -- rounds further than this from the camera shed none
	MaxBanks: number, -- colour x size emitter banks kept (least recently used dropped)
	BodyBurst: { string }, -- burst emitters played on a body hit
	-- (death goo) GooBurst counts: strings and beads (x the preset's), trails and drips on the heads, live goo bits
	-- (their own budget), full bursts at once (more are drawn thin)
	Goo: { StrandScale: number, BeadScale: number, Trails: boolean, Drips: boolean, MaxLive: number, MaxBursts: number },
	-- (muzzle shot) what a gun's muzzle shot draws besides its flash: the spikes, the ring, the streak, and each shot's
	-- chance of a drip off the barrel
	MuzzleShot: { Spikes: boolean, Ring: boolean, Streak: boolean, Dribble: number },
}

-- (round 8, 2026-11-14, audit shared #41 + the lead's follow-up) the five particle images below come from other
-- creators (the splat flipbook and the glow spark are the game's uploads of their original files). The game has its
-- OWN replacements, original art drawn for it with the same frame layout, size, fade and grey
-- (reference/own_textures). The switch is this ModuleScript's attribute "OwnTextures", read once at require:
-- unset / false = the other creators' images (the look until the user picks), true = the game's own (from the next
-- client start).
local OWN_TEXTURES = script:GetAttribute("OwnTextures") == true
local PACK_TEXTURES = {
	-- 4x4 glossy toon splash: the original file of purpl3_dev's rbxassetid://109217745540546 (unloadable by the game),
	-- uploaded for the game (an earlier rebuild from its preview: rbxassetid://123316620726866, unused)
	Splat = "rbxassetid://92734552606620",
	Swirl = "rbxassetid://125371106485273", -- 4x4 swirl ring "Meh32" (purpl3_dev)
	Specs = "rbxassetid://13332328212", -- 4x4 spinning disc "3d coin" (PrimeVoxel)
	Drop = "rbxassetid://8271975883", -- teardrop "ShardDrop" (Yuruzuu)
	-- "glowspark": the original file of rider286's rbxassetid://7922645282 (unloadable by the game), uploaded for the game
	Spark = "rbxassetid://118023948914656",
}
local OWN_IMAGES = {
	Splat = "rbxassetid://96352458267527", -- 4x4 glossy toon ink splash (own_textures/art/ink_splat.png)
	Swirl = "rbxassetid://95788227612519", -- 4x4 swirling ink ring that breaks up (own_textures/art/ink_swirl.png)
	Specs = "rbxassetid://137879478941844", -- 4x4 spinning ink disc (ink_glint.png; the specks show frame 1)
	Drop = "rbxassetid://105343743930105", -- teardrop (ink_drop.png)
	Spark = "rbxassetid://108642319283615", -- a white glow dot with a soft halo, off centre (ink_spark.png)
}
local TEXTURES = if OWN_TEXTURES then OWN_IMAGES else PACK_TEXTURES
local SPLAT_FLIPBOOK = TEXTURES.Splat
local SWIRL_FLIPBOOK = TEXTURES.Swirl
local SPECS_FLIPBOOK = TEXTURES.Specs
local SHARD_DROP = TEXTURES.Drop
local GLOW_SPARK = TEXTURES.Spark

local SPLAT_SIZE: Points = {
	{ 0, 0 },
	{ 0.0598504, 3.02232 },
	{ 0.163342, 5.90071 },
	{ 0.293017, 7.91559 },
	{ 0.437656, 8.77911 },
	{ 0.613466, 9.35479 },
	{ 1, 9.35479 },
}

return Immutable.deepFreeze({
	-- Shot impacts are drawn at Size / ReferenceSize (paint ImpactRadius 3.4 studs = the pack's scale), within
	-- MinScale..MaxScale. Emitter sizes apply to live particles, so they come in a few fixed sizes (banks):
	-- the nearest of Buckets to the impact's scale.
	Impact = {
		ReferenceSize = 3.4, -- InkAK / InkPistol paint ImpactRadius
		ShotScale = 0.62, -- the pack's 9.4-stud splat x this for a ReferenceSize shot (a design choice: ~6 studs; 1 = the pack's size)
		MinScale = 0.3,
		MaxScale = 2.2,
		Buckets = { 0.4, 0.62, 1.1, 1.8, 3, 5, 8 }, -- multiples of the pack's size (3-8: ripples as wide as a slam;
		-- impacts stop at MaxScale, nearest 1.8)
		Lift = 0.06, -- studs off the surface (the flat splat never sinks into it)
		BigSize = 6, -- impacts this size or more (bombs, specials, rockets) are "big": more drops and globs
		Big = { CountScale = 1.6, BlobScale = 1.75 },
		WallNormalY = 0.5, -- |normal.Y| below this: a wall (the drops still fall)
		-- (VFX audit) ProjectileRenderer draws a big impact (size >= MinSize) of the same ink within Radius x its size
		-- of one drawn in the last Window seconds only once (a bomb's splat + its paint's PaintImpactBig)
		Dedupe = { MinSize = 4, Window = 0.5, Radius = 0.6 },
	},

	Emitters = {
		-- ChocoVFX: the splat lying on the surface (its particle faces the emission direction = the normal)
		SplatFlat = {
			Texture = SPLAT_FLIPBOOK,
			Size = SPLAT_SIZE,
			Transparency = { { 0, 0 }, { 1, 0 } },
			Lifetime = { 0.690602, 0.690602 },
			Speed = { 0.00098479, 0.00098479 },
			SpreadAngle = { 0, 0 },
			Rotation = { -360, 360 },
			RotSpeed = { 0, 0 },
			Acceleration = Vector3.zero,
			Drag = 0,
			LightEmission = 0,
			LightInfluence = 0,
			-- the splat art is mid grey (body 0.54 sRGB = 0.25 linear, shading bands 0.25 sRGB, white highlights): x4 puts
			-- the body at the ink itself, like the ground paint (user, 2026-10-08: x2 read too dark; the pack's 5.54
			-- clipped tangerine to gold)
			Brightness = 4,
			ZOffset = 1,
			EmissionDirection = "Top",
			Orientation = "VelocityPerpendicular",
			Flipbook = { Layout = "Grid4x4", Mode = "OneShot", Framerate = 25.8462 },
			EmitCount = 1,
		},
		-- ChocoVFX: the same splash standing up to the camera
		SplatFace = {
			Texture = SPLAT_FLIPBOOK,
			Size = SPLAT_SIZE,
			Transparency = { { 0, 0 }, { 1, 0 } },
			Lifetime = { 0.690602, 0.690602 },
			Speed = { 0.00098479, 0.00098479 },
			SpreadAngle = { 0, 0 },
			Rotation = { -360, 360 },
			RotSpeed = { 0, 0 },
			Acceleration = Vector3.zero,
			Drag = 0,
			LightEmission = 0,
			LightInfluence = 0,
			-- the splat art is mid grey (body 0.54 sRGB = 0.25 linear, shading bands 0.25 sRGB, white highlights): x4 puts
			-- the body at the ink itself, like the ground paint (user, 2026-10-08: x2 read too dark; the pack's 5.54
			-- clipped tangerine to gold)
			Brightness = 4,
			ZOffset = 0.1,
			EmissionDirection = "Top",
			Orientation = "FacingCamera",
			Flipbook = { Layout = "Grid4x4", Mode = "OneShot", Framerate = 25.8462 },
			EmitCount = 1,
		},
		-- ChocoVFX "PuddleDrops": teardrops thrown off the splat
		PuddleDrops = {
			Texture = SHARD_DROP,
			Size = { { 0, 0 }, { 0.12315, 1.27416, 0.574223 }, { 1, 0 } },
			Transparency = { { 0, 0 }, { 1, 0 } },
			Squash = { { 0, 0.404651 }, { 1, -0.348837 } },
			Lifetime = { 0.3216, 0.380073 },
			Speed = { 49.1018, 52.7844 },
			SpreadAngle = { 90, 90 },
			Rotation = { -90, -90 },
			RotSpeed = { 0, 0 },
			Acceleration = Vector3.new(0, -49.6886, 0),
			Drag = 8.55098,
			LightEmission = 0, -- the pack's -2 darkened the teardrops to brown; 0 / 1 = the ink, like the paint
			LightInfluence = 0,
			Brightness = 1,
			ZOffset = 0,
			EmissionDirection = "Top",
			Orientation = "VelocityParallel",
			EmitCount = 6,
			SpeedScales = true,
		},
		-- the burst Part's "Meh32": a swirl ring
		Swirl = {
			Texture = SWIRL_FLIPBOOK,
			Size = {
				{ 0, 0 },
				{ 0.0461347, 2.57558 },
				{ 0.117207, 3.89819 },
				{ 0.193267, 4.45507 },
				{ 0.300499, 4.76831 },
				{ 0.456359, 4.97715 },
				{ 1, 5.32519 },
			},
			Transparency = {
				{ 0, 0.680851 },
				{ 0.0866834, 0.356383 },
				{ 0.183417, 0.62766 },
				{ 0.321608, 0.819149 },
				{ 0.485679, 0.9 },
				{ 0.656289, 0.96875 },
				{ 1, 1 },
			},
			Lifetime = { 0.690112, 0.690112 },
			Speed = { 0.00251474, 0.00251474 },
			SpreadAngle = { 0, 0 },
			Rotation = { -360, 360 },
			RotSpeed = { 0, 0 },
			Acceleration = Vector3.zero,
			Drag = 0,
			LightEmission = 0,
			LightInfluence = 0,
			Brightness = 1, -- the pack's 3: a white swirl at 1 = the paint's colour (calibrated 2026-10-08)
			ZOffset = 0,
			EmissionDirection = "Top",
			Orientation = "FacingCamera",
			Flipbook = { Layout = "Grid4x4", Mode = "OneShot", Framerate = 20 },
			EmitCount = 1,
		},
		-- the burst Part's "SparksLinger"
		SparksLinger = {
			Texture = GLOW_SPARK,
			Size = {
				{ 0, 0 },
				{ 0.0604113, 0.355503, 0.0375328 },
				{ 0.116967, 0.284403, 0.0372592 },
				{ 0.424165, 0.118501, 0.0241017 },
				{ 1, 0 },
			},
			Transparency = { { 0, 0 }, { 1, 0 } },
			Lifetime = { 0.159509, 1.27607 },
			Speed = { 13.5953, 50.9822 },
			SpreadAngle = { 100, 100 },
			Rotation = { -360, 360 },
			RotSpeed = { -313.461, 313.461 },
			Acceleration = Vector3.new(0, 6.44565, 0),
			Drag = 15.673,
			LightEmission = -1,
			LightInfluence = 0.15,
			Brightness = 6.715,
			ZOffset = 3.51507,
			EmissionDirection = "Top",
			Orientation = "FacingCamera",
			EmitCount = 15,
			SpeedScales = true,
		},
		-- the burst Part's "specs233": shiny specks (the flipbook stays on its first frame: 0 fps)
		Specs = {
			Texture = SPECS_FLIPBOOK,
			Size = { { 0, 0 }, { 0.100811, 0.471819, 0.0140094 }, { 1, 0 } },
			Transparency = { { 0, 0 }, { 1, 0 } },
			Squash = { { 0, -0.5625, 0.375 }, { 1, 0 } },
			Lifetime = { 0.382822, 1.14847 },
			Speed = { 9.72455, 29.1737 },
			SpreadAngle = { 360, 360 },
			Rotation = { 0, 0 },
			RotSpeed = { 0, 0 },
			Acceleration = Vector3.new(0, 2.71251, 0),
			Drag = 6.94145,
			LightEmission = 1,
			LightInfluence = 0,
			Brightness = 1,
			ZOffset = 0,
			EmissionDirection = "Front",
			Orientation = "VelocityParallel",
			Flipbook = { Layout = "Grid4x4", Mode = "Loop", Framerate = 0 },
			EmitCount = 8,
			SpeedScales = true,
		},
		-- the burst Part's splat flipbook (smaller, glowing a little)
		BurstSplat = {
			Texture = SPLAT_FLIPBOOK,
			Size = {
				{ 0, 0 },
				{ 0.0598504, 1.75893 },
				{ 0.163342, 3.43409 },
				{ 0.293017, 4.60671 },
				{ 0.437656, 5.10926 },
				{ 0.613466, 5.44429 },
				{ 1, 5.44429 },
			},
			Transparency = { { 0, 0 }, { 1, 0 } },
			Lifetime = { 0.590533, 0.590533 },
			Speed = { 0.000670247, 0.000670247 },
			SpreadAngle = { 0, 0 },
			Rotation = { -360, 360 },
			RotSpeed = { 0, 0 },
			Acceleration = Vector3.zero,
			Drag = 0,
			LightEmission = 0, -- the pack's 0.65 (additive) glowed the burst gold over light backgrounds
			LightInfluence = 0,
			-- the splat art is mid grey (body 0.54 sRGB = 0.25 linear, shading bands 0.25 sRGB, white highlights): x4 puts
			-- the body at the ink itself, like the ground paint (user, 2026-10-08: x2 read too dark; the pack's 5.54
			-- clipped tangerine to gold)
			Brightness = 4,
			ZOffset = 0.1,
			EmissionDirection = "Top",
			Orientation = "FacingCamera",
			Flipbook = { Layout = "Grid4x4", Mode = "OneShot", Framerate = 25.8462 },
			EmitCount = 1,
		},
		-- (all guns, 2026-10-08) the muzzle splash: the burst splat played fast and small, and a few
		-- teardrops spat along the shot (sizes are x the Muzzle bank's scale)
		MuzzleSplat = {
			Texture = SPLAT_FLIPBOOK,
			Size = { { 0, 0 }, { 0.12, 2.2 }, { 0.4, 3.4 }, { 1, 3.8 } },
			Transparency = { { 0, 0 }, { 0.7, 0 }, { 1, 0.6 } },
			Lifetime = { 0.26, 0.3 },
			Speed = { 0.0007, 0.0007 },
			SpreadAngle = { 0, 0 },
			Rotation = { -360, 360 },
			RotSpeed = { 0, 0 },
			Acceleration = Vector3.zero,
			Drag = 0,
			LightEmission = 0,
			LightInfluence = 0,
			Brightness = 4, -- like the splats: the art's grey body = the ink
			ZOffset = 0.3,
			EmissionDirection = "Top",
			Orientation = "FacingCamera",
			Flipbook = { Layout = "Grid4x4", Mode = "OneShot", Framerate = 25.8462 },
			EmitCount = 1,
		},
		MuzzleDrops = {
			Texture = SHARD_DROP,
			Size = { { 0, 0 }, { 0.12315, 1.1, 0.4 }, { 1, 0 } },
			Transparency = { { 0, 0 }, { 1, 0 } },
			Squash = { { 0, 0.404651 }, { 1, -0.348837 } },
			Lifetime = { 0.22, 0.3 },
			Speed = { 49.1018, 52.7844 },
			SpreadAngle = { 24, 24 },
			Rotation = { -90, -90 },
			RotSpeed = { 0, 0 },
			Acceleration = Vector3.new(0, -49.6886, 0),
			Drag = 8.55098,
			LightEmission = 0,
			LightInfluence = 0,
			Brightness = 1,
			ZOffset = 0.3,
			EmissionDirection = "Top",
			Orientation = "VelocityParallel",
			EmitCount = 3,
			SpeedScales = true,
		},
		-- (muzzle shot, 2026-10-11) the muzzle shot riding a gun's barrel (ShotVfx:MuzzleShot; LockedToPart: it moves with
		-- the gun; sizes are studs for a rifle, x MuzzleShot's scale): the pack's splat flipbook as a quick ink flash just
		-- ahead of the tip (OneShot: its 16 frames over 0.13 s instead of the splat's 0.69 s) ...
		MuzzleFlash = {
			Texture = SPLAT_FLIPBOOK,
			Size = { { 0, 0.3 }, { 0.25, 0.85 }, { 0.6, 1.05 }, { 1, 1.1 } },
			Transparency = { { 0, 0 }, { 0.6, 0 }, { 1, 0.7 } },
			Lifetime = { 0.12, 0.14 },
			Speed = { 0.0007, 0.0007 },
			SpreadAngle = { 0, 0 },
			Rotation = { -360, 360 },
			RotSpeed = { 0, 0 },
			Acceleration = Vector3.zero,
			Drag = 0,
			LightEmission = 0,
			LightInfluence = 0,
			Brightness = 4, -- like the splats: the art's grey body = the ink
			ZOffset = 0.3,
			EmissionDirection = "Top",
			Orientation = "FacingCamera",
			Flipbook = { Layout = "Grid4x4", Mode = "OneShot", Framerate = 25.8462 },
			EmitCount = 1,
		},
		-- ... the pack's teardrops ("ShardDrop", PuddleDrops' squash) shot forward in a narrow cone, drag stopping them
		-- within ~1.5 studs: the flash's spikes ...
		MuzzleSpikes = {
			Texture = SHARD_DROP,
			Size = { { 0, 0.3 }, { 0.3, 0.5, 0.08 }, { 1, 0 } },
			Transparency = { { 0, 0 }, { 1, 0.2 } },
			Squash = { { 0, 0.404651 }, { 1, -0.348837 } },
			Lifetime = { 0.08, 0.12 },
			Speed = { 26, 38 },
			SpreadAngle = { 16, 16 },
			Rotation = { -90, -90 },
			RotSpeed = { 0, 0 },
			Acceleration = Vector3.zero,
			Drag = 18,
			LightEmission = 0,
			LightInfluence = 0,
			Brightness = 1,
			ZOffset = 0.3,
			EmissionDirection = "Top",
			Orientation = "VelocityParallel",
			EmitCount = 4,
			SpeedScales = true,
		},
		-- ... and the burst Part's swirl ring ("Meh32") popping off the muzzle around the shot's line
		MuzzleRing = {
			Texture = SWIRL_FLIPBOOK,
			Size = { { 0, 0.2 }, { 0.3, 0.75 }, { 1, 1.05 } },
			Transparency = { { 0, 0.35 }, { 0.3, 0.45 }, { 0.7, 0.85 }, { 1, 1 } },
			Lifetime = { 0.16, 0.18 },
			Speed = { 4, 4 },
			SpreadAngle = { 0, 0 },
			Rotation = { -360, 360 },
			RotSpeed = { 0, 0 },
			Acceleration = Vector3.zero,
			Drag = 6,
			LightEmission = 0,
			LightInfluence = 0,
			Brightness = 1, -- as Swirl: the white swirl at 1 = the paint's colour
			ZOffset = 0.2,
			EmissionDirection = "Top",
			Orientation = "VelocityPerpendicular",
			Flipbook = { Layout = "Grid4x4", Mode = "OneShot", Framerate = 20 },
			EmitCount = 1,
		},
		-- (teleport, 2026-10-09) teardrops (the pack's "ShardDrop", like PuddleDrops) hanging along a Super Jump's
		-- arc and slowly falling: the dotted ink arc of the reference (Screen Recording 2026-10-08 at 8.41.14 PM)
		TrailDrops = {
			Texture = SHARD_DROP,
			Size = { { 0, 0 }, { 0.08, 1.1, 0.3 }, { 0.7, 0.85 }, { 1, 0 } },
			Transparency = { { 0, 0 }, { 0.8, 0 }, { 1, 1 } },
			Squash = { { 0, 0.404651 }, { 1, -0.348837 } },
			Lifetime = { 0.75, 1.1 },
			Speed = { 1.5, 4.5 },
			SpreadAngle = { 180, 180 },
			Rotation = { -90, -90 },
			RotSpeed = { 0, 0 },
			Acceleration = Vector3.new(0, -16, 0),
			Drag = 1.5,
			LightEmission = 0,
			LightInfluence = 0,
			Brightness = 1,
			ZOffset = 0,
			EmissionDirection = "Top",
			Orientation = "VelocityParallel",
			EmitCount = 2,
		},
		-- (teleport) the burst Part's swirl ring ("Meh32", the pack's values) lying flat on the ground (its particle
		-- faces the emission direction = the normal, like SplatFlat): the ripple of a Super Jump's launch, landing and
		-- landing marker
		SwirlFlat = {
			Texture = SWIRL_FLIPBOOK,
			Size = {
				{ 0, 0 },
				{ 0.0461347, 2.57558 },
				{ 0.117207, 3.89819 },
				{ 0.193267, 4.45507 },
				{ 0.300499, 4.76831 },
				{ 0.456359, 4.97715 },
				{ 1, 5.32519 },
			},
			Transparency = {
				{ 0, 0.680851 },
				{ 0.0866834, 0.356383 },
				{ 0.183417, 0.62766 },
				{ 0.321608, 0.819149 },
				{ 0.485679, 0.9 },
				{ 0.656289, 0.96875 },
				{ 1, 1 },
			},
			Lifetime = { 0.690112, 0.690112 },
			Speed = { 0.00251474, 0.00251474 },
			SpreadAngle = { 0, 0 },
			Rotation = { -360, 360 },
			RotSpeed = { 0, 0 },
			Acceleration = Vector3.zero,
			Drag = 0,
			LightEmission = 0,
			LightInfluence = 0,
			Brightness = 1, -- as Swirl: the white swirl at 1 = the paint's colour
			ZOffset = 0,
			EmissionDirection = "Top",
			Orientation = "VelocityPerpendicular",
			Flipbook = { Layout = "Grid4x4", Mode = "OneShot", Framerate = 20 },
			EmitCount = 1,
		},
		-- (teleport) the landing marker: teardrops climbing its ink column from the ring (the reference's column with
		-- ink drops rising in it)
		RiseDrops = {
			Texture = SHARD_DROP,
			Size = { { 0, 0 }, { 0.15, 0.9, 0.25 }, { 0.8, 0.6 }, { 1, 0 } },
			Transparency = { { 0, 0.05 }, { 0.75, 0.15 }, { 1, 1 } },
			Squash = { { 0, 0.404651 }, { 1, -0.348837 } },
			Lifetime = { 0.7, 1.1 },
			Speed = { 12, 22 },
			SpreadAngle = { 6, 6 },
			Rotation = { -90, -90 },
			RotSpeed = { 0, 0 },
			Acceleration = Vector3.new(0, 6, 0),
			Drag = 0.6,
			LightEmission = 0,
			LightInfluence = 0,
			Brightness = 1,
			ZOffset = 0,
			EmissionDirection = "Top",
			Orientation = "VelocityParallel",
			EmitCount = 1,
		},
		-- (teleport) shiny specks (the burst Part's "specs233") rising with them
		RiseSpecs = {
			Texture = SPECS_FLIPBOOK,
			Size = { { 0, 0 }, { 0.1, 0.42, 0.012 }, { 1, 0 } },
			Transparency = { { 0, 0 }, { 1, 0 } },
			Squash = { { 0, -0.5625, 0.375 }, { 1, 0 } },
			Lifetime = { 0.5, 0.9 },
			Speed = { 8, 16 },
			SpreadAngle = { 14, 14 },
			Rotation = { 0, 0 },
			RotSpeed = { 0, 0 },
			Acceleration = Vector3.new(0, 2.71251, 0),
			Drag = 1.5,
			LightEmission = 1,
			LightInfluence = 0,
			Brightness = 1,
			ZOffset = 0,
			EmissionDirection = "Top",
			Orientation = "VelocityParallel",
			Flipbook = { Layout = "Grid4x4", Mode = "Loop", Framerate = 0 },
			EmitCount = 1,
		},
		-- (VFX audit, 2026-10-09) little teardrops (the pack's "ShardDrop") kicked up behind a swimming squid
		WakeDrops = {
			Texture = SHARD_DROP,
			Size = { { 0, 0 }, { 0.12, 0.55, 0.15 }, { 1, 0 } },
			Transparency = { { 0, 0 }, { 1, 0 } },
			Squash = { { 0, 0.404651 }, { 1, -0.348837 } },
			Lifetime = { 0.25, 0.4 },
			Speed = { 6, 11 },
			SpreadAngle = { 25, 25 },
			Rotation = { -90, -90 },
			RotSpeed = { 0, 0 },
			Acceleration = Vector3.new(0, -50, 0),
			Drag = 3,
			LightEmission = 0,
			LightInfluence = 0,
			Brightness = 1,
			ZOffset = 0,
			EmissionDirection = "Top",
			Orientation = "VelocityParallel",
			EmitCount = 2,
		},
		-- (VFX audit) the Ink Tempest's rain: the pack's teardrops falling from the cloud (SpecialVisuals' rate emitter
		-- reads this look; Rate is per second over the cloud)
		RainDrops = {
			Texture = SHARD_DROP,
			Size = { { 0, 0.55 }, { 1, 0.45 } },
			Transparency = { { 0, 0.05 }, { 0.85, 0.1 }, { 1, 1 } },
			Squash = { { 0, 0.6 }, { 1, 0.6 } },
			Lifetime = { 0.25, 0.35 },
			Speed = { 60, 80 },
			SpreadAngle = { 2, 2 },
			Rotation = { -90, -90 },
			RotSpeed = { 0, 0 },
			Acceleration = Vector3.zero,
			Drag = 0,
			LightEmission = 0,
			LightInfluence = 0,
			Brightness = 1,
			ZOffset = 0,
			EmissionDirection = "Bottom",
			Orientation = "VelocityParallel",
			EmitCount = 1,
		},
		-- (squid, 2026-10-08) the pale swirl rings on a squid's own ink where it dives in, pops out and swims (the
		-- reference video's whitish rings): SwirlFlat's pack values, its paint tint mixed toward white (Sheen)
		SwirlSheen = {
			Texture = SWIRL_FLIPBOOK,
			Size = {
				{ 0, 0 },
				{ 0.0461347, 2.57558 },
				{ 0.117207, 3.89819 },
				{ 0.193267, 4.45507 },
				{ 0.300499, 4.76831 },
				{ 0.456359, 4.97715 },
				{ 1, 5.32519 },
			},
			Transparency = {
				{ 0, 0.680851 },
				{ 0.0866834, 0.356383 },
				{ 0.183417, 0.62766 },
				{ 0.321608, 0.819149 },
				{ 0.485679, 0.9 },
				{ 0.656289, 0.96875 },
				{ 1, 1 },
			},
			Lifetime = { 0.690112, 0.690112 },
			Speed = { 0.00251474, 0.00251474 },
			SpreadAngle = { 0, 0 },
			Rotation = { -360, 360 },
			RotSpeed = { 0, 0 },
			Acceleration = Vector3.zero,
			Drag = 0,
			LightEmission = 0,
			LightInfluence = 0,
			Brightness = 1,
			ZOffset = 0,
			EmissionDirection = "Top",
			Orientation = "VelocityPerpendicular",
			Flipbook = { Layout = "Grid4x4", Mode = "OneShot", Framerate = 20 },
			EmitCount = 1,
			Sheen = 0.3,
		},
		-- (squid) the little bubble rings popping where a squid dives (the reference's small white circles): the swirl
		-- ring at bubble size, facing the camera; its flipbook breaks the ring up as it pops
		InkBubbles = {
			Texture = SWIRL_FLIPBOOK,
			Size = { { 0, 0.45 }, { 0.25, 0.8 }, { 1, 0.9 } },
			Transparency = { { 0, 0.15 }, { 0.6, 0.35 }, { 1, 1 } },
			Lifetime = { 0.4, 0.65 },
			Speed = { 3, 7 },
			SpreadAngle = { 70, 70 },
			Rotation = { -180, 180 },
			RotSpeed = { -60, 60 },
			Acceleration = Vector3.new(0, -6, 0),
			Drag = 4,
			LightEmission = 0,
			LightInfluence = 0,
			Brightness = 1,
			ZOffset = 0,
			EmissionDirection = "Top",
			Orientation = "FacingCamera",
			Flipbook = { Layout = "Grid4x4", Mode = "OneShot", Framerate = 8 }, -- slower than the swirl: a ring a moment, then it pops
			EmitCount = 5,
			Sheen = 0.6,
		},
	} :: { [string]: EmitterSpec },

	-- What plays where. A surface hit (ground, wall, ceiling) lays the ChocoVFX splat; a body hit (predicted
	-- local rounds) plays the burst Part.
	Sets = {
		Surface = { "SplatFlat", "SplatFace", "PuddleDrops" },
		Body = { "Swirl", "BurstSplat", "SparksLinger", "Specs" },
		-- big impacts (bombs, specials, rockets) add the burst Part's swirl, specks and sparks to the splat
		Big = { "Swirl", "Specs", "SparksLinger" },
		Muzzle = { "MuzzleSplat", "MuzzleDrops" },
		-- (muzzle shot, 2026-10-11) a gun's muzzle shot on its barrel: the flash, its spikes, the ring (+ the streak, globs
		-- and drips: ShotVfx:MuzzleShot)
		MuzzleShot = { "MuzzleFlash", "MuzzleSpikes", "MuzzleRing" },
		-- (teleport) the teardrops hanging along a Super Jump's arc, and the swirl ring lying flat (launch, landing,
		-- the landing marker's ripples)
		JumpTrail = { "TrailDrops" },
		JumpRipple = { "SwirlFlat" },
		-- (VFX audit, 2026-10-09) FXController recipes (FXConfig Recipes' Ink lines)
		Hit = { "BurstSplat", "PuddleDrops" }, -- ink smacking a body
		Sparks = { "SparksLinger" }, -- a confirmed hit (or a grey blocked one)
		Drops = { "PuddleDrops" }, -- teardrops (jumps, landings, hits)
		Glint = { "Specs" }, -- shiny specks (special ready, respawn)
		Shimmer = { "RiseSpecs" }, -- one rising speck (special ready glow)
		Wake = { "WakeDrops" }, -- a swimmer's wake
		Sputter = { "MuzzleDrops" }, -- an empty trigger's dry sputter
		-- (squid, 2026-10-08) FXController's FormSplash / DiveSplash / SwimWake
		DiveRipple = { "SwirlSheen" }, -- the pale swirl ring on a squid's own ink
		Bubbles = { "InkBubbles" }, -- little bubble rings popping where a squid dives
	},

	-- Textures that fail to load (asset permissions) are swapped for these group-owned images.
	Fallbacks = {
		-- the splat flipbook -> the group's ink splat silhouette (InkSplatterScreen Splat1), a still image
		[SPLAT_FLIPBOOK] = {
			Texture = "rbxassetid://100490368720940",
			SizeScale = 0.62,
			Transparency = { { 0, 0 }, { 0.45, 0.05 }, { 0.75, 0.55 }, { 1, 1 } },
			Brightness = 1, -- a solid white image: 1 = the ink
		},
		-- the glowspark -> the coin drop's soft white glow
		[GLOW_SPARK] = {
			Texture = "rbxassetid://133418377138852",
			SizeScale = 1.6,
		},
	} :: { [string]: FallbackSpec },

	-- (round 8, audit shared #41 + follow-up) the images that draw the splat, the swirl ring, the specks, the teardrops
	-- and the glow spark (the "OwnTextures" attribute, see the top of this file): Pack = the other creators' images,
	-- Own = the game's own replacements. The Fallbacks above are keyed by the picked splat and spark.
	OwnTextures = { Enabled = OWN_TEXTURES, Pack = PACK_TEXTURES, Own = OWN_IMAGES },

	-- The trail every ink round draws ("TrailUno"): width = WidthPerRadius x the round's hit radius (the pack's
	-- wide trail, 0.652 studs, on a 0.6-radius round), clamped.
	Trail = {
		WidthPerRadius = 0.65167 / 0.6,
		MinWidth = 0.32,
		MaxWidth = 1.4,
		-- the pack flies 0.25 s; at 150-185 studs/s that is a 40-stud streak, so ours is shorter
		Lifetime = 0.13,
		MinLength = 0.1,
		-- the pack's 7.72 washed every ink out to white (its own pink went near white too), and its LightInfluence
		-- 0.55 let the sun (Lighting.Brightness 3 on the maps) push tangerine to pale yellow (playtests). (paint
		-- match, 2026-10-09) 1 / 0.15 + LightEmission 0.1 still drew it paler and brighter than the paint (blue by
		-- 34/255, measured): now unlit in the paint's colour (ShotVfx.paintTint, Brightness x PaintLook.Scale)
		Brightness = 1,
		LightEmission = 0,
		LightInfluence = 0,
		Transparency = { { 0, 0 }, { 0.767218, 0.308511 }, { 0.838843, 0.824468 }, { 0.914601, 0.973404 }, { 1, 1 } },
		WidthScale = { { 0, 1 }, { 0.30402, 1 }, { 1, 0 } },
		-- (2026-10-11, user request: fade the shot trail's near end in first person) the shooter's own round leaving
		-- within NearSpawn studs of the camera (first person: the gameplay muzzle is ~2.4 studs from the eye) shows
		-- from NearStart studs out, its head fading in over NearFade more, so the trail's near end never fills the screen
		NearSpawn = 9,
		NearStart = 7,
		NearFade = 3,
		-- head (newest) -> tail: { time, mix toward white, value scale } of the paint tint (PaintLook)
		Color = { { 0, 0, 1 }, { 0.35, 0, 1 }, { 1, 0, 0.88 } },
	},

	-- The round itself: the old ink blob, smaller, as the trail's head.
	Head = {
		Scale = 0.62, -- of the old round (width max(0.6, 2 x radius), length x 2.4)
		Reflectance = 0.12,
	},

	-- Ink-mesh drips falling off a flying round (the round's own sphere mesh, small).
	Drip = {
		Every = 7, -- studs of flight between two drips
		First = 5, -- studs of flight before the first (clear of the muzzle)
		Size = { 0.24, 0.36 }, -- x the round's width
		Stretch = 1.9, -- length / width along the drip's velocity
		Carry = 0.08, -- fraction of the round's velocity a drip keeps
		Drop = { 2, 6 }, -- studs/s down at the start
		Jitter = 2.2, -- studs/s sideways
		Gravity = 72,
		Life = { 0.32, 0.46 }, -- seconds (shrinking over the last Shrink of it)
		Shrink = 0.4,
		Probe = 16, -- studs down to find the floor the drip lands on (it pops there)
		MaxLive = 140,
	},

	-- Ink-mesh globs thrown out of an impact (the round's sphere mesh again).
	Blob = {
		Size = { 0.32, 0.55 }, -- studs at scale 1 (x the impact's scale)
		Stretch = 1.7,
		Speed = { 9, 19 }, -- studs/s at scale 1 (x sqrt(scale))
		Spread = 62, -- degrees around the normal
		Gravity = 72,
		Life = { 0.3, 0.46 },
		Shrink = 0.45,
		BodyBack = 0.6, -- a body hit throws them back toward the shooter (blend of -direction and up)
		MaxLive = 120,
	},

	-- The charger's shot (ProjectileRenderer:PlayBeam): a straight ribbon in the trail's style, head at the
	-- target, thinning and fading out, dripping along its length.
	Beam = {
		Duration = 0.24,
		WidthScale = 2.2, -- x the charger's streak width (WeaponConfig BeamWidth 0.35 at full charge)
		TailWidth = 0.5, -- the muzzle end's width, x the head's
		Thin = 0.45, -- width lost over the fade
		DripEvery = 6, -- studs
		MaxDrips = 14,
		-- (paint match) the trail's look: unlit, the paint's colour (Brightness x PaintLook.Scale)
		Brightness = 1,
		LightEmission = 0,
		LightInfluence = 0,
		MaxLive = 12,
	},

	-- (all guns, 2026-10-08) the muzzle splash every shot plays where its rounds leave (ProjectileRenderer groups the
	-- rounds of one shot: a shotgun blast is one bigger splash): the Muzzle set in a small bank + ink-mesh globs.
	Muzzle = {
		Scale = 0.4, -- bank scale (MuzzleSplat 3.8 x 0.4 = 1.5 studs)
		PerExtraRound = 0.08, -- + scale per extra round of the shot (pellets), up to MaxScale
		MaxScale = 0.62,
		Globs = 2, -- ink-mesh globs spat along the shot (+1 per 3 extra rounds)
		GlobSpeed = { 14, 26 },
		GlobSize = { 0.22, 0.34 },
		Spread = 22, -- degrees
		Group = 0.6, -- studs: rounds leaving this close together in one frame are one shot
		Beam = 0.62, -- the charger's shot: a bigger splash
		Rocket = 0.62,
	},

	-- (muzzle shot, 2026-10-11; the user: "a small muzzle shot coming out of the guns showing a player a little extra
	-- shooting detail", from the game's impact, trail and mesh) Every gun's shot plays a muzzle shot on the shooter's
	-- VISIBLE barrel: FXController hints each shot with its puppet's Muzzle attachment (the held gun's tip; in first
	-- person the view gun's). It replaces the splash above for those shots; the splash stays for shots without a barrel
	-- (the showroom, a hidden puppet) and the other splashes (Super Jump launch, squid form). A pooled rig follows the
	-- barrel while it shows (its emitters LockedToPart): the Sets.MuzzleShot flash, spikes and ring, a streak in the
	-- round trail's look from the tip to the shot's path (the round's own line starts at the gameplay muzzle, off the
	-- gun), an ink-mesh glob, and now and then a drip off the barrel (DripStyles.Muzzle).
	MuzzleShot = {
		Scale = 1, -- a rifle / pistol shot (the emitters' sizes are studs at 1)
		PerExtraRound = 0.06, -- + scale per extra round of the shot (a shotgun's pellets), up to MaxScale
		MaxScale = 1.4,
		Big = 1.5, -- the charger's shot and the rocket
		Near = { Distance = 5, Scale = 0.7 }, -- a barrel this close to the camera (first person) draws smaller
		FlashAhead = 0.25, -- studs ahead of the tip the flash and ring start (x scale)
		MaxGap = 6, -- studs: a hinted barrel further than this from the shot's origin isn't its own (the splash plays)
		-- The arsenal guns sit yawed GunYaw inside their models (the barrel toward the grip's -X side; measured by the
		-- weapon showroom, reference/weapon_showroom/A_NOTES.md) and their Grip.Muzzle is 0.26-0.48 studs beside the
		-- barrel's tip. The tips in grip space, measured 2026-10-11 by raycasting each WeaponModels gun's meshes along its
		-- barrel (the centre of the frontmost hits; the AK and pistol match the showroom's measured tips within 0.004).
		-- A gun not listed uses its Muzzle attachment and the shot's way.
		GunYaw = math.rad(16),
		Tips = {
			InkAK = Vector3.new(-0.367, 0.437, -2.048),
			InkBurstRifle = Vector3.new(-0.31, 0.397, -1.8),
			InkShotgun = Vector3.new(-0.335, 0.51, -1.892),
			InkSniper = Vector3.new(-0.476, 0.463, -2.61),
			InkRPG = Vector3.new(-0.361, 0.582, -2.302),
			InkPistol = Vector3.new(-0.256, 0.56, -1.569),
		},
		HintRadius = 1.5, -- studs: a hint goes with the frame's shot leaving within this of its origin
		Streak = {
			Reach = 3.5, -- studs along the shot's path past the tip it reaches to (x scale)
			MinLength = 1.5, -- studs (x scale)
			Width = 0.4, -- at the tip (x scale); the far end x TailWidth
			TailWidth = 0.45,
			Life = 0.08, -- seconds
			Thin = 0.5, -- width lost over the fade
		},
		Globs = 1, -- ink-mesh globs spat along the shot (+1 per 3 extra rounds)
		BigGlobs = 2,
		GlobSpeed = { 12, 20 },
		GlobSize = { 0.16, 0.26 },
		Spread = 18, -- degrees
		DribbleEvery = 0.35, -- seconds: at most one drip off a barrel this often (each shot's chance: the tier's)
		DribbleSpeed = 8, -- studs/s along the shot given to the drip (DripStyles.Muzzle keeps its Carry share)
		DribbleWidth = 1,
		Hold = 0.25, -- seconds a rig follows its barrel after a shot (longer than its particles' and streak's lives)
		MaxRigs = 24, -- barrels showing at once (more: the least recently fired one's rig is taken)
		-- (2026-11-05, user: "When someone charges up the sniper make it so that the beam comes from the barrel of the
		-- gun") a charger's laser sight and its shot ribbon start at the shooter's visible barrel tip (when it's within
		-- MaxGap of the shot's origin); false = from the gameplay muzzle again, as before
		BeamFromBarrel = true,
	},

	-- The charger's charge: an ink orb gathering at the muzzle while its laser sight is up (width grows with charge).
	Orb = {
		-- (2026-11-05, user: "Remove the ink/gooey bubble when someone charges up the sniper and any other weapon that has
		-- it") no orb on any laser sight; true = the 2026-10-08 orb again (at the sight's start)
		Enabled = false,
		SizePerWidth = 4.6, -- studs of orb per stud of laser width (LaserWidth 0.08 -> 0.2)
		MinSize = 0.3,
		MaxSize = 1.1,
		Pulse = 0.1, -- +- fraction
		PulseRate = 11, -- rad/s
		SpeckEvery = 0.12, -- seconds between ink specks thrown off a growing orb
	},

	-- Ink trails on thrown and launched things (the round trail's look, wider and longer).
	Trails = {
		Grenade = { Width = 0.9, Lifetime = 0.22 },
		Rocket = { Width = 1.1, Lifetime = 0.2 },
		Canister = { Width = 1.3, Lifetime = 0.26 },
		-- (teleport) a Super Jump seen by everyone else: the round's trail, squid-wide, a long streak across the sky
		SuperJump = { Width = 2.2, Lifetime = 0.42 },
		-- the jumper's own: the camera rides right behind them, so a thin, short one (no ink smeared over the view)
		SuperJumpSelf = { Width = 0.7, Lifetime = 0.1 },
		-- (death goo) a goo string's head: a short streak while it flies out, next to nothing once it hangs
		Goo = { Width = 0.8, Lifetime = 0.16 },
	},
	ThrownDrip = {
		Every = 5, -- studs of flight between two drips off a grenade / canister / rocket
		MinSpeed = 8, -- studs/s: slower (rolling, resting) drops none
		Width = 0.9,
	},
	Bounce = {
		MinSpeed = 6, -- studs/s into the surface: softer bounces make no splat
		Size = 1.6, -- PlayImpact size (a small splat)
	},
	-- Tidal Slam: a ring of ink-mesh globs bursting out along the ground.
	Ring = {
		Count = 16,
		Speed = { 22, 34 }, -- studs/s outward
		Up = { 8, 16 }, -- studs/s up
		Size = { 0.45, 0.8 },
		Life = { 0.45, 0.7 },
	},
	-- Ink Tempest: small splats where the rain lands under the cloud.
	Rain = {
		Every = 0.12, -- seconds between two splats per cloud
		Size = 1.3,
		Probe = 80, -- studs down from the cloud
		DropRate = 90, -- (VFX audit) Emitters.RainDrops per second under the cloud
	},

	-- (teleport, 2026-10-09; the user: the trail "w/ little ink goo" when a player jumps to a teammate, "the impact
	-- when the user lands", and "an area vfx of where the teammate is going to land" redesigned with this VFX)
	-- Super Jump ink, drawn on every client by MapController's JumpMarkers. References: Screen Recording 2026-10-08
	-- at 8.41.14 PM (an enemy's view) and 8.43.00 PM (the jumper's view).
	SuperJump = {
		Lift = 1.2, -- studs above the jumper's feet point the trail and goo follow (the squid's body)
		Trail = "SuperJump", -- Trails preset seen by everyone else
		SelfTrail = "SuperJumpSelf", -- ... and by the jumper
		DropsEvery = 1.6, -- studs of flight between two puffs of TrailDrops (at most one a frame: the dotted arc)
		GooEvery = 6, -- studs of flight between two ink-mesh goo drops (DripStyles.JumpGoo)
		GooWidth = 1.5, -- their size scale
		Range = 420, -- studs from the camera the flight's and the marker's ink still show within (jumps cross the map)
		LaunchScale = 1.1, -- the launch's splash pointing up (muzzle splash bank scale)
		RippleScale = 1.8, -- the flat swirl ripple of the launch and the landing (bank scale: ~9.6 studs across)
		LandSize = 6.5, -- PlayImpact size of the landing (>= Impact.BigSize: the big splat with swirl, specks, sparks)
		LandWait = 0.3, -- seconds the landing waits at most for the visible jumper to come down
		LandNear = 3.5, -- studs: the visible jumper this close to the landing spot has come down
		PulseEvery = { Charge = 0.55, Launch = 0.3 }, -- seconds between two swirl ripples on the landing marker
		PulseScale = 1.8, -- their bank scale (the swirl ring just inside the marker's ring)
		Field = "JumpMarker", -- Fields preset under the landing marker
		MaxFlightSpeed = 600, -- studs/s: a bigger move between two frames is a snap (no ink laid along it)
	},
	-- Ink-mesh drip looks other than a round's (ShotVfx:Drip's `style`; sizes x the width given).
	DripStyles = {
		-- (teleport) goo shaken off a super jumper: bigger drops that hang a moment, then fall
		JumpGoo = {
			Size = { 0.3, 0.55 },
			Stretch = 1.5,
			Carry = 0.05, -- of the jumper's velocity
			Drop = { 0, 3 }, -- studs/s down at the start
			Jitter = 3,
			Gravity = 46,
			Life = { 0.6, 0.95 },
			Shrink = 0.35,
		},
		-- (muzzle shot, 2026-10-11) ink dribbling off a gun's barrel after a shot: small, falling off the tip
		Muzzle = {
			Size = { 0.2, 0.3 },
			Stretch = 1.6,
			Carry = 0.1, -- of the velocity given (MuzzleShot.DribbleSpeed along the shot)
			Drop = { 0.5, 2 },
			Jitter = 0.5,
			Gravity = 60,
			Life = { 0.35, 0.5 },
			Shrink = 0.4,
		},
	},
	-- (death goo, 2026-10-09) ShotVfx:GooBurst presets: strings of ink-mesh globs bursting out of something. Each
	-- string is a head glob carrying the round's ink trail (a Trails preset) and shedding goo drips (DripStyles), with
	-- beads strung out behind it: they all leave along the head's line at a share of its speed, so the string
	-- stretches out (big at the tip, small near the body), then drag slows them; they hang, droop and shrink away.
	-- From the user's death video (Screen Recording 2026-10-09 at 1.37.44 PM: ~10-12 strings, gone by ~0.8 s);
	-- reference/death_vfx/PLAN.md. Counts are High's (x the tier's Goo scales).
	GooBursts = {
		Death = {
			Strands = 12,
			Beads = 6, -- behind each head
			Speed = { 30, 45 }, -- studs/s of a head at scale 1 (x scale): with Drag, ~10 studs of reach (PLAN D3)
			BeadSpeed = { 0.25, 0.95 }, -- the beads' share of their head's speed: near the body .. next to the head
			Jitter = 2.5, -- degrees a bead leaves off its head's line (a little wobble; 5 scattered the strings)
			Drag = 3.5, -- 1/s: speed x e^(-Drag t)
			Gravity = 18, -- studs/s^2: a light droop
			Start = 0.4, -- studs out of the middle they start (x scale)
			HeadSize = { 0.7, 0.9 }, -- studs (x scale)
			BeadSize = { 0.65, 0.3 }, -- next to the head .. near the body (x scale)
			Stretch = 1.4, -- drawn this long along the flight at full speed, round once it hangs
			HeadLife = { 0.85, 1 },
			BeadLife = { 0.65, 0.9 }, -- the video's strings still hang at +0.75 s, gone by ~+0.85 s
			Shrink = 0.35, -- the share of the life spent shrinking away
			Cone = 105, -- degrees around the surface's normal the strings spread over (on a wall at most 90 - Jitter - 5)
			FloorProbe = 12, -- studs below the burst it looks for the floor (a string that reaches it ends there)
			AltShare = 1 / 3, -- strings in the second ink (the victim's own), when there is one (PLAN D1)
			Trail = "Goo", -- Trails preset on the heads (tiers with Goo.Trails)
			Drip = "JumpGoo", -- DripStyles shed by the heads (tiers with Goo.Drips)
			DripEvery = 0.3, -- seconds between two drips off a head (Edit preview: every 0.12 s left ~70 drips per death)
			DripWidth = 1,
			-- studs from the camera: everything / half the strings, no trails or drips / none (the burst's other
			-- lines still play)
			Lod = { Full = 70, Thin = 150, ThinShare = 0.5 },
			-- the victim's own view (PLAN D5): strings at least Angle degrees off the camera's way, bits within Near
			-- studs of the camera hidden
			CameraSafe = { Angle = 35, Near = 3 },
		},
		-- (crate VFX v2, 2026-10-12, reference/skin_crates/vfx_v2) a crate bursting open: the death strings as an
		-- upward fountain out of the chest (axis = up), arcing back down onto the floor; two inks (rarity + the crate's)
		CrateOpen = {
			Strands = 10,
			Beads = 5,
			Speed = { 20, 30 },
			BeadSpeed = { 0.25, 0.95 },
			Jitter = 2.5,
			Drag = 3,
			Gravity = 26, -- falls back down around the crate
			Start = 0.5,
			HeadSize = { 0.5, 0.65 },
			BeadSize = { 0.42, 0.22 },
			Stretch = 1.4,
			HeadLife = { 1, 1.2 },
			BeadLife = { 0.7, 1 },
			Shrink = 0.35,
			Cone = 72, -- a fountain that arcs around the gun (at 55 the strings hid the reveal: playtest 2026-10-12)
			FloorProbe = 14,
			AltShare = 0.35,
			Trail = "Goo",
			Drip = "JumpGoo",
			DripEvery = 0.3,
			DripWidth = 1,
			Lod = { Full = 90, Thin = 170, ThinShare = 0.5 },
			CameraSafe = { Angle = 35, Near = 3 },
		},
		-- (crate VFX v2) Legendary+: goo fireworks bursting every way high above the open crate (rarity + the crate's ink;
		-- a white second ink drew as flat paper shards in the playtest)
		CrateFirework = {
			Strands = 14,
			Beads = 4,
			Speed = { 20, 30 },
			BeadSpeed = { 0.3, 0.95 },
			Jitter = 3,
			Drag = 2.4,
			Gravity = 12,
			Start = 0.3,
			HeadSize = { 0.42, 0.58 },
			BeadSize = { 0.38, 0.2 },
			Stretch = 1.3,
			HeadLife = { 1.1, 1.4 },
			BeadLife = { 0.8, 1.1 },
			Shrink = 0.4,
			Cone = 180,
			FloorProbe = 20,
			AltShare = 0.4,
			Trail = "Goo",
			Drip = "JumpGoo",
			DripEvery = 0.35,
			DripWidth = 0.8,
			Lod = { Full = 110, Thin = 200, ThinShare = 0.5 },
			CameraSafe = { Angle = 35, Near = 3 },
		},
	},
	-- Areas of rising ink (ShotVfx:Field), refreshed every frame while they show.
	Fields = {
		-- (teleport) the Super Jump landing marker: an ink column (two beams in the trail's style) with teardrops and
		-- specks climbing it from a ring
		JumpMarker = {
			Points = 8, -- emission points around the ring (+ one in the middle)
			RingAt = 0.45, -- x the radius
			Emitters = { -- particles per second per point (x the tier's CountScale)
				{ Name = "RiseDrops", Rate = 2.2 },
				{ Name = "RiseSpecs", Rate = 0.7 },
			},
			Scale = 1, -- emitter size scale
			Column = {
				Height = 70,
				-- the trail's look (paint match): unlit, the paint's colour (Brightness x PaintLook.Scale)
				Brightness = 1,
				LightEmission = 0,
				LightInfluence = 0,
				Pulse = 0.08, -- +- width
				PulseRate = 7, -- rad/s
				FadeTime = 0.3, -- seconds the column fades out once the marker goes
				Beams = {
					-- a faint wide glow, a soft body, then a brighter core (stacked flat beams read as a soft round
					-- column; one alone looked like a plank up close, Edit preview 2026-10-09); White = mix toward
					-- white, Width = { base, top }
					{ Width = { 6.6, 5 }, White = 0.05, Transparency = { { 0, 0.8 }, { 0.3, 0.88 }, { 1, 1 } } },
					{ Width = { 3.6, 2.6 }, White = 0.1, Transparency = { { 0, 0.55 }, { 0.35, 0.72 }, { 1, 1 } } },
					{ Width = { 1.1, 0.6 }, White = 0.3, Transparency = { { 0, 0.2 }, { 0.5, 0.6 }, { 1, 1 } } },
				},
			},
		},
		-- (crate VFX v2, 2026-10-12) the rarity geyser over an open crate (Rare / Epic): the landing marker's column,
		-- shorter, with more teardrops climbing it; slimmer and fainter, since the reveal card sits in front of it (the
		-- marker's core hid the card's text in the playtest)
		CrateGeyser = {
			Points = 6,
			RingAt = 0.5,
			Emitters = {
				{ Name = "RiseDrops", Rate = 3 },
				{ Name = "RiseSpecs", Rate = 1.2 },
			},
			Scale = 0.9,
			Column = {
				Height = 30,
				Brightness = 1,
				LightEmission = 0,
				LightInfluence = 0,
				Pulse = 0.1,
				PulseRate = 8,
				FadeTime = 0.35,
				Beams = {
					{ Width = { 2.4, 1.6 }, White = 0.05, Transparency = { { 0, 0.86 }, { 0.3, 0.92 }, { 1, 1 } } },
					{ Width = { 1.3, 0.85 }, White = 0.12, Transparency = { { 0, 0.7 }, { 0.35, 0.82 }, { 1, 1 } } },
					{ Width = { 0.45, 0.25 }, White = 0.3, Transparency = { { 0, 0.5 }, { 0.5, 0.75 }, { 1, 1 } } },
				},
			},
		},
		-- (crate VFX v2) Legendary+: the tall one, seen across the lobby
		CrateGeyserBig = {
			Points = 8,
			RingAt = 0.5,
			Emitters = {
				{ Name = "RiseDrops", Rate = 3.4 },
				{ Name = "RiseSpecs", Rate = 1.6 },
			},
			Scale = 1,
			Column = {
				Height = 60,
				Brightness = 1,
				LightEmission = 0,
				LightInfluence = 0,
				Pulse = 0.12,
				PulseRate = 9,
				FadeTime = 0.4,
				Beams = {
					{ Width = { 3.2, 2.2 }, White = 0.05, Transparency = { { 0, 0.84 }, { 0.3, 0.91 }, { 1, 1 } } },
					{ Width = { 1.7, 1.1 }, White = 0.12, Transparency = { { 0, 0.66 }, { 0.35, 0.8 }, { 1, 1 } } },
					{ Width = { 0.55, 0.3 }, White = 0.3, Transparency = { { 0, 0.45 }, { 0.5, 0.72 }, { 1, 1 } } },
				},
			},
		},
	},
	-- (VFX audit, 2026-10-09) the Tidal Slam's shockwave with effects: the flat swirl ripple, sized to the blast
	-- radius (SwirlFlat's last Size keypoint x the bank scale is its width)
	Slam = {
		SwirlSpan = 5.32519,
		MaxScale = 8,
	},
	-- Quality tiers (FXController's GraphicsQuality rules, FXController/Quality).
	Quality = {
		Low = {
			CountScale = 0.5,
			MaxDistance = 120,
			MaxImpactsPerFrame = 6,
			Blobs = 2,
			Drips = false,
			DripDistance = 0,
			MaxBanks = 4,
			BodyBurst = { "Swirl", "BurstSplat" },
			Goo = { StrandScale = 0.42, BeadScale = 0.34, Trails = false, Drips = false, MaxLive = 60, MaxBursts = 2 },
			MuzzleShot = { Spikes = true, Ring = false, Streak = true, Dribble = 0 },
		},
		Medium = {
			CountScale = 0.75,
			MaxDistance = 170,
			MaxImpactsPerFrame = 10,
			Blobs = 3,
			Drips = true,
			DripDistance = 90,
			MaxBanks = 6,
			BodyBurst = { "Swirl", "BurstSplat", "SparksLinger", "Specs" },
			Goo = { StrandScale = 0.67, BeadScale = 0.67, Trails = true, Drips = false, MaxLive = 140, MaxBursts = 3 },
			MuzzleShot = { Spikes = true, Ring = true, Streak = true, Dribble = 0.2 },
		},
		High = {
			CountScale = 1,
			MaxDistance = 220,
			MaxImpactsPerFrame = 14,
			Blobs = 4,
			Drips = true,
			DripDistance = 140,
			MaxBanks = 8,
			BodyBurst = { "Swirl", "BurstSplat", "SparksLinger", "Specs" },
			Goo = { StrandScale = 1, BeadScale = 1, Trails = true, Drips = true, MaxLive = 260, MaxBursts = 3 },
			MuzzleShot = { Spikes = true, Ring = true, Streak = true, Dribble = 0.3 },
		},
	} :: { [string]: TierSpec },
	TierRefresh = 2, -- seconds between GraphicsQuality checks

	-- The pack's own colours (reference; the game uses the shooter's ink).
	PackColors = {
		Green = { { 0, Color3.fromRGB(80, 255, 100) }, { 0.188581, Color3.fromRGB(103, 255, 104) }, { 0.564014, Color3.fromRGB(150, 255, 111) }, { 1, Color3.fromRGB(176, 255, 115) } },
		Pink = { { 0, Color3.fromRGB(255, 123, 193) }, { 1, Color3.fromRGB(255, 51, 105) } },
	},
	-- (paint match, 2026-10-09; the user: "fix the colors of the impact to match the paint that lands on the ground,
	-- and if the trail isn't the same") How the ground paint renders, measured in Edit under the maps' Lighting for
	-- all 10 team inks (reference/vfx_color): PaintRenderer's paint is a lit Texture and, in linear light, shows
	-- Gain x ink + Lift per channel (the sun, and a bluish sky that lifts blue most). Every ink-coloured particle,
	-- trail and beam is drawn unlit with tint = (Gain x ink + Lift) / Scale and Brightness x Scale, so it renders
	-- like the paint whatever the team's ink (ShotVfx.paintTint): each channel within 4-14/255 of the paint, where
	-- the old white mix (+14..22 %) was off by 20-45 and washed blue out to pastel.
	PaintLook = {
		Gain = { 1.183, 1.366, 1.882 },
		Lift = { 0, 0.0043, 0.0224 },
		Scale = 2, -- Brightness multiplier: the largest Gain + Lift, rounded up (tints stay <= 1)
	},
	-- Impact particles' colour over their life: { time, mix toward white, value scale } of the paint tint.
	ParticleColor = { { 0, 0, 1 }, { 1, 0, 1 } },
})
