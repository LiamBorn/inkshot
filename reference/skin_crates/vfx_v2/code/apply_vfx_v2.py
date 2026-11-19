"""Crate VFX v2 (2026-10-12): re-applies the crate ink presets + hooks to fresh sources.
   python3 apply_vfx_v2.py   (reads code/before/*.lua, writes code/new/*.lua; every anchor must match exactly once)
"""
import os, sys

HERE = os.path.dirname(os.path.abspath(__file__))


def patch(name, out_name, edits):
    src = open(os.path.join(HERE, "before", name)).read()
    for old, new in edits:
        n = src.count(old)
        if n != 1:
            sys.exit(f"{name}: anchor matched {n} times:\n{old[:200]}")
        src = src.replace(old, new)
    open(os.path.join(HERE, "new", out_name), "w").write(src)
    h = 0
    for b in src.encode():
        h = (h * 31 + b) % 4294967296
    print(out_name, h)


# ---------------------------------------------------------------- ShotVfxConfig: crate presets
GOO = """			CameraSafe = { Angle = 35, Near = 3 },
		},
	},
	-- Areas of rising ink (ShotVfx:Field), refreshed every frame while they show."""
GOO_NEW = """			CameraSafe = { Angle = 35, Near = 3 },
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
	-- Areas of rising ink (ShotVfx:Field), refreshed every frame while they show."""

FIELD = """					{ Width = { 1.1, 0.6 }, White = 0.3, Transparency = { { 0, 0.2 }, { 0.5, 0.6 }, { 1, 1 } } },
				},
			},
		},
	},"""
FIELD_NEW = """					{ Width = { 1.1, 0.6 }, White = 0.3, Transparency = { { 0, 0.2 }, { 0.5, 0.6 }, { 1, 1 } } },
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
	},"""

patch("ShotVfxConfig.lua", "ShotVfxConfig.lua", [(GOO, GOO_NEW), (FIELD, FIELD_NEW)])

# ---------------------------------------------------------------- CrateShow: the ink layer for Default crates
T1, T2, T3, T4, T5 = "\t", "\t\t", "\t\t\t", "\t\t\t\t", "\t\t\t\t\t"
show = [
    ("local CrateReveal = require(script.Parent.CrateReveal)\n",
     "local CrateReveal = require(script.Parent.CrateReveal)\nlocal CrateInk = require(script.Parent.CrateInk) -- (crate VFX v2, 2026-10-12) the game's ink VFX\n"),
    (T1 + "Camera: (() -> Vector3?)?,\n}",
     T1 + "Camera: (() -> Vector3?)?,\n" + T1 + "-- (crate VFX v2) ProjectileRenderer's ink API (CrateInk.fromRenderer): the show is drawn with the game's\n"
     + T1 + "-- ink VFX; nil = the hand-made effects (specs, rollback)\n" + T1 + "Effects: CrateInk.Effects?,\n}"),
    (T1 + "local lite = opts.Lod == \"Lite\"\n",
     T1 + "local lite = opts.Lod == \"Lite\"\n" + T1 + "local ink: CrateInk.Effects? = if opts.Effects ~= nil and not lite then opts.Effects else nil -- (crate VFX v2)\n"),
    (T3 + "AddEffect = addEffect,\n" + T3 + "OneShot = oneShot,\n",
     T3 + "AddEffect = addEffect,\n" + T3 + "OneShot = oneShot,\n" + T3 + "Ink = ink, -- (crate VFX v2)\n" + T3 + "OpenerPosition = opts.OpenerPosition,\n"),
    (T3 + "rings.Add({ Color = WHITE, T0 = run.Land, R1 = size * 1.4, Life = 0.4, Width = 0.7 })\n"
     + T3 + "rings.Add({ Color = rc, T0 = O, R1 = 3.5 + order * 1.1, Life = 0.55 })\n",
     T3 + "if ink == nil then -- (crate VFX v2) the ink draws the landing and the open instead\n"
     + T4 + "rings.Add({ Color = WHITE, T0 = run.Land, R1 = size * 1.4, Life = 0.4, Width = 0.7 })\n"
     + T4 + "rings.Add({ Color = rc, T0 = O, R1 = 3.5 + order * 1.1, Life = 0.55 })\n" + T3 + "end\n"),
    (T3 + "addEffect(CrateFx.ribbon(anchor, {\n" + T4 + "Color = run.Accent,\n" + T4 + "T0 = run.Fall,\n" + T4 + "T1 = run.Land,\n"
     + T4 + "Height = function(t: number): number\n" + T5 + "return dropHeight(run, t)\n" + T4 + "end,\n" + T3 + "}, beam))\n",
     T3 + "if ink == nil then\n"
     + T4 + "addEffect(CrateFx.ribbon(anchor, {\n" + T5 + "Color = run.Accent,\n" + T5 + "T0 = run.Fall,\n" + T5 + "T1 = run.Land,\n"
     + T5 + "Height = function(t: number): number\n" + T5 + "\treturn dropHeight(run, t)\n" + T5 + "end,\n" + T4 + "}, beam))\n"
     + T3 + "else\n"
     + T4 + "-- (crate VFX v2) Super Jump marker + flight + landing, goo fountain, ink geyser, squid-dive melt\n"
     + T4 + "local inkOrder, inkRun = order, run\n"
     + T4 + "addEffect(CrateInk.crate(ink, {\n"
     + T5 + "Key = folder.Name .. \":\" .. k,\n" + T5 + "Style = \"Default\",\n" + T5 + "Floor = pos,\n" + T5 + "Width = size,\n"
     + T5 + "Height = h,\n" + T5 + "Accent = run.Accent,\n" + T5 + "Rarity = rc,\n" + T5 + "Order = order,\n"
     + T5 + "Compact = count >= 5,\n" + T5 + "Drop = run.Drop,\n" + T5 + "Fall = run.Fall,\n" + T5 + "Land = run.Land,\n"
     + T5 + "Thumps = times.Thumps,\n" + T5 + "Open = O,\n" + T5 + "Collect = H,\n" + T5 + "Melt = times.Melt,\n" + T5 + "End = End,\n"
     + T5 + "DropHeight = function(t: number): number\n" + T5 + "\treturn dropHeight(inkRun, t)\n" + T5 + "end,\n"
     + T5 + "Shown = function(t: number): Color3\n" + T5 + "\treturn CrateFx.tierColor(CrateMath.tierShown(t, times, inkOrder))\n" + T5 + "end,\n"
     + T5 + "Opener = opts.OpenerPosition,\n"
     + T4 + "}))\n"
     + T3 + "end\n"),
    (T3 + "oneShot(run.Land, \"LandGlobs\", function()\n", T3 + "oneShot(run.Land, \"LandGlobs\", if ink ~= nil then function() end else function()\n"),
    (T3 + "oneShot(O, \"OpenGlobs\", function()\n", T3 + "oneShot(O, \"OpenGlobs\", if ink ~= nil then function() end else function()\n"),
    (T4 + "local sparkles = CrateFx.sparkles(crate.Inner or anchor, {\n", T4 + "local sparkles = if ink ~= nil then nil else CrateFx.sparkles(crate.Inner or anchor, {\n"),
    (T4 + "addEffect(sparkles)\n" + T4 + "oneShot(O + 0.1, \"Sparkles\", sparkles.Emit)\n",
     T4 + "if sparkles ~= nil then\n" + T5 + "addEffect(sparkles)\n" + T5 + "oneShot(O + 0.1, \"Sparkles\", sparkles.Emit)\n" + T4 + "end\n"),
    (T3 + "if order >= 5 then\n" + T4 + "local confetti", T3 + "if order >= 5 and ink == nil then\n" + T4 + "local confetti"),
    (T3 + "if order >= MYTHIC then\n" + T4 + "local outer = CrateFx.rings(folder, pos)", T3 + "if order >= MYTHIC and ink == nil then\n" + T4 + "local outer = CrateFx.rings(folder, pos)"),
    (T2 + "if order >= MYTHIC then\n" + T3 + "addEffect(CrateFx.ribbon(anchor, nil, {", T2 + "if order >= MYTHIC and ink == nil then\n" + T3 + "addEffect(CrateFx.ribbon(anchor, nil, {"),
]
patch("CrateShow.lua", "CrateShow.lua", show)

# ---------------------------------------------------------------- Styles.Koi: the ink layer for the Koi Crate
koi = [
    ("local CrateReveal = require(Crates.CrateReveal)\n",
     "local CrateReveal = require(Crates.CrateReveal)\nlocal CrateInk = require(Crates.CrateInk) -- (crate VFX v2, 2026-10-12)\n"),
    (T1 + "Lite: boolean,\n", T1 + "Lite: boolean,\n" + T1 + "Ink: any?, -- (crate VFX v2) CrateInk.Effects: draw with the game's ink VFX (nil = the hand-made effects)\n"
     + T1 + "OpenerPosition: (() -> Vector3?)?,\n"),
    (T1 + "local origin = ctx.Origin\n", T1 + "local origin = ctx.Origin\n" + T1 + "local ink = ctx.Ink -- (crate VFX v2)\n"),
    (T3 + "for i = 0, 2 do\n" + T4 + "ripples[i + 1].Add({\n", T3 + "for i = 0, if ink ~= nil then -1 else 2 do -- (crate VFX v2) the ink draws the ripples\n" + T4 + "ripples[i + 1].Add({\n"),
    (T3 + "ringA.Add({ Color = rc, T0 = O + 0.05, R1 = (4 + order) * s * 1.4, Life = 0.6 })\n",
     T3 + "if ink == nil then\n" + T4 + "ringA.Add({ Color = rc, T0 = O + 0.05, R1 = (4 + order) * s * 1.4, Life = 0.6 })\n" + T3 + "end\n"),
    (T3 + "ctx.AddEffect(CrateFx.ribbon(anchor, {\n" + T4 + "Color = RED,\n" + T4 + "T0 = run.Fall,\n" + T4 + "T1 = run.Land,\n"
     + T4 + "Height = function(t: number): number\n" + T5 + "return run.FallFrom * (1 - easeIn(clamp((t - run.Fall) / K.Fall)))\n" + T4 + "end,\n" + T3 + "}, beam))\n",
     T3 + "if ink == nil then\n"
     + T4 + "ctx.AddEffect(CrateFx.ribbon(anchor, {\n" + T5 + "Color = RED,\n" + T5 + "T0 = run.Fall,\n" + T5 + "T1 = run.Land,\n"
     + T5 + "Height = function(t: number): number\n" + T5 + "\treturn run.FallFrom * (1 - easeIn(clamp((t - run.Fall) / K.Fall)))\n" + T5 + "end,\n" + T4 + "}, beam))\n"
     + T3 + "else\n"
     + T4 + "-- (crate VFX v2) the Koi Crate in the game's ink: red trail and landing, pearl ripples, gold latch sparks,\n"
     + T4 + "-- the goo fountain, the geyser, the squid-dive sink\n"
     + T4 + "local inkRun, inkOrder, inkLatch = run, order, latchPart\n"
     + T4 + "ctx.AddEffect(CrateInk.crate(ink, {\n"
     + T5 + "Key = folder.Name .. \":\" .. k,\n" + T5 + "Style = \"Koi\",\n" + T5 + "Floor = pos,\n" + T5 + "Width = footprint,\n"
     + T5 + "Height = 2.45 * s,\n" + T5 + "Accent = RED,\n" + T5 + "Alt = GOLD, -- (pearl drew baby blue in the paint look)\n" + T5 + "Rarity = rc,\n" + T5 + "Order = order,\n"
     + T5 + "Compact = count >= 5,\n" + T5 + "Drop = run.Drop,\n" + T5 + "Fall = run.Fall,\n" + T5 + "Land = run.Land,\n"
     + T5 + "Thumps = times.Thumps,\n" + T5 + "Unlock = U,\n" + T5 + "Open = O,\n" + T5 + "Collect = H,\n" + T5 + "Melt = sinkAt,\n" + T5 + "End = End,\n"
     + T5 + "DropHeight = function(t: number): number\n" + T5 + "\treturn inkRun.FallFrom * (1 - easeIn(clamp((t - inkRun.Fall) / K.Fall)))\n" + T5 + "end,\n"
     + T5 + "Shown = function(t: number): Color3\n" + T5 + "\treturn CrateFx.tierColor(CrateMath.tierShown(t, times, inkOrder))\n" + T5 + "end,\n"
     + T5 + "Opener = ctx.OpenerPosition,\n"
     + T5 + "Latch = function(): Vector3?\n" + T5 + "\treturn inkLatch.Position\n" + T5 + "end,\n"
     + T5 + "Forward = if toOpener.Magnitude > 1e-3 then toOpener.Unit else nil,\n"
     + T4 + "}))\n"
     + T3 + "end\n"),
    (T3 + "ctx.OneShot(run.Land, \"LandGlobs\", function()\n", T3 + "ctx.OneShot(run.Land, \"LandGlobs\", if ink ~= nil then function() end else function()\n"),
    (T3 + "ctx.OneShot(O + 0.05, \"OpenGlobs\", function()\n", T3 + "ctx.OneShot(O + 0.05, \"OpenGlobs\", if ink ~= nil then function() end else function()\n"),
    (T3 + "local sparks = CrateFx.sparkles(latchPart, {\n", T3 + "local sparks = if ink ~= nil then nil else CrateFx.sparkles(latchPart, {\n"),
    (T3 + "ctx.AddEffect(sparks)\n" + T3 + "ctx.OneShot(U, \"LatchSparks\", sparks.Emit)\n",
     T3 + "if sparks ~= nil then\n" + T4 + "ctx.AddEffect(sparks)\n" + T4 + "ctx.OneShot(U, \"LatchSparks\", sparks.Emit)\n" + T3 + "end\n"),
    (T3 + "if order >= 4 then\n" + T4 + "local sparkles = CrateFx.sparkles(seamPart, {", T3 + "if order >= 4 and ink == nil then\n" + T4 + "local sparkles = CrateFx.sparkles(seamPart, {"),
    (T3 + "if order >= 5 then\n" + T4 + "local confetti", T3 + "if order >= 5 and ink == nil then\n" + T4 + "local confetti"),
    (T3 + "local sinking = CrateFx.sparkles(anchor, {\n", T3 + "local sinking = if ink ~= nil then nil else CrateFx.sparkles(anchor, {\n"),
    (T3 + "ctx.AddEffect(sinking)\n" + T3 + "ctx.OneShot(sinkAt - 0.1, \"SinkSparkles\", sinking.Emit)\n",
     T3 + "if sinking ~= nil then\n" + T4 + "ctx.AddEffect(sinking)\n" + T4 + "ctx.OneShot(sinkAt - 0.1, \"SinkSparkles\", sinking.Emit)\n" + T3 + "end\n"),
]
patch("StylesKoi.lua", "StylesKoi.lua", koi)

# ---------------------------------------------------------------- CrateController: hand the shows the ink API
ctl = [
    ("local CrateOverlay = require(script.CrateOverlay)\n",
     "local CrateOverlay = require(script.CrateOverlay)\n\n"
     "-- (crate VFX v2, 2026-10-12, reference/skin_crates/vfx_v2) the shows draw with the game's ink VFX (ProjectileRenderer's\n"
     "-- ink API through Client.Crates.CrateInk) while the game runs. Rollback: INK_FX = false (the hand-made effects).\n"
     "local INK_FX = true\n"
     "local inkLookedUp = false\n"
     "local inkEffects: any = nil\n"
     "local function crateInk(): any\n"
     "\tif not INK_FX or not RunService:IsRunning() then\n"
     "\t\treturn nil\n"
     "\tend\n"
     "\tif not inkLookedUp then\n"
     "\t\tinkLookedUp = true\n"
     "\t\tlocal ok, effects = pcall(function(): any\n"
     "\t\t\tlocal client = script.Parent.Parent\n"
     "\t\t\tlocal CrateInk = require(client.Crates.CrateInk) :: any\n"
     "\t\t\tlocal renderer = require(client.Rendering.ProjectileRenderer) :: any\n"
     "\t\t\treturn CrateInk.fromRenderer(renderer)\n"
     "\t\tend)\n"
     "\t\tinkEffects = if ok then effects else nil\n"
     "\tend\n"
     "\treturn inkEffects\n"
     "end\n"),
    ("\t\tClock = env.Clock,\n", "\t\tClock = env.Clock,\n\t\tEffects = crateInk(), -- (crate VFX v2)\n"),
]
patch("CrateController.lua", "CrateController.lua", ctl)
