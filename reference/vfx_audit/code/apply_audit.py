# Re-applies the VFX audit of 2026-10-09 (every remaining old-style effect to the new ink look) to fresh sources.
#   python3 -I apply_audit.py <pulled sources dir> <out dir>
# Sources (as pulled): ShotVfxConfig, ShotVfx, ProjectileRenderer, FXConfig, FXController, SpecialVisuals, BombVisuals,
# SubSpecialController (.lua). Every anchor must match exactly once, or nothing is written. Parts live in ./parts.
import os
import sys

SRC, OUT = sys.argv[1], sys.argv[2]
PARTS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "parts")


def part(name):
    with open(os.path.join(PARTS, name)) as f:
        return f.read()


def load(name):
    with open(os.path.join(SRC, name)) as f:
        return f.read()


def patch(text, anchor, replacement, label):
    count = text.count(anchor)
    if count != 1:
        raise SystemExit("%s: anchor found %d times:\n%s" % (label, count, anchor[:200]))
    return text.replace(anchor, replacement)


def between(text, start, end, replacement, label):
    """Replaces text from `start` (included) up to `end` (kept)."""
    if text.count(start) != 1 or text.count(end) != 1:
        raise SystemExit("%s: start x%d, end x%d" % (label, text.count(start), text.count(end)))
    i = text.index(start)
    j = text.index(end)
    if j < i:
        raise SystemExit(label + ": end before start")
    return text[:i] + replacement + text[j:]


results = {}

# ---------------------------------------------------------------- ShotVfxConfig
s = load("ShotVfxConfig.lua")
s = patch(s, "\tOwner: shot VFX (reference/shot_vfx/CHANGES.md).\n]]",
          "\t(VFX audit, 2026-10-09) the rest of the game's ink moments use the same look (FXController recipes' Ink lines:\n"
          "\tSets Hit / Sparks / Drops / Glint / Shimmer / Wake / Sputter, WakeDrops; the Tempest's RainDrops; the slam's\n"
          "\tswirl ripple, Slam; big-impact Dedupe; reference/vfx_audit/CHANGES.md).\n"
          "\tOwner: shot VFX (reference/shot_vfx/CHANGES.md).\n]]", "cfg header")
s = patch(s, "\t\tBuckets = { 0.4, 0.62, 1.1, 1.8 }, -- multiples of the pack's size\n",
          "\t\tBuckets = { 0.4, 0.62, 1.1, 1.8, 3, 5, 8 }, -- multiples of the pack's size (3-8: ripples as wide as a slam;\n"
          "\t\t-- impacts stop at MaxScale, nearest 1.8)\n", "cfg buckets")
s = patch(s, "\t\tWallNormalY = 0.5, -- |normal.Y| below this: a wall (the drops still fall)\n",
          "\t\tWallNormalY = 0.5, -- |normal.Y| below this: a wall (the drops still fall)\n"
          "\t\t-- (VFX audit) ProjectileRenderer draws a big impact (size >= MinSize) of the same ink within Radius x its size\n"
          "\t\t-- of one drawn in the last Window seconds only once (a bomb's splat + its paint's PaintImpactBig)\n"
          "\t\tDedupe = { MinSize = 4, Window = 0.5, Radius = 0.6 },\n", "cfg dedupe")
s = patch(s, "\t} :: { [string]: EmitterSpec },\n", part("cfg_emitters.lua") + "\t} :: { [string]: EmitterSpec },\n", "cfg emitters")
s = patch(s, '\t\tJumpRipple = { "SwirlFlat" },\n\t},\n',
          '\t\tJumpRipple = { "SwirlFlat" },\n'
          "\t\t-- (VFX audit, 2026-10-09) FXController recipes (FXConfig Recipes' Ink lines)\n"
          '\t\tHit = { "BurstSplat", "PuddleDrops" }, -- ink smacking a body\n'
          '\t\tSparks = { "SparksLinger" }, -- a confirmed hit (or a grey blocked one)\n'
          '\t\tDrops = { "PuddleDrops" }, -- teardrops (jumps, landings, hits)\n'
          '\t\tGlint = { "Specs" }, -- shiny specks (special ready, respawn)\n'
          '\t\tShimmer = { "RiseSpecs" }, -- one rising speck (special ready glow)\n'
          '\t\tWake = { "WakeDrops" }, -- a swimmer\'s wake\n'
          '\t\tSputter = { "MuzzleDrops" }, -- an empty trigger\'s dry sputter\n'
          "\t},\n", "cfg sets")
s = patch(s, "\t\tProbe = 80, -- studs down from the cloud\n",
          "\t\tProbe = 80, -- studs down from the cloud\n"
          "\t\tDropRate = 90, -- (VFX audit) Emitters.RainDrops per second under the cloud\n", "cfg rain")
s = patch(s, "\t-- Quality tiers (FXController's GraphicsQuality rules, FXController/Quality).\n",
          part("cfg_rest.lua") + "\t-- Quality tiers (FXController's GraphicsQuality rules, FXController/Quality).\n", "cfg slam")
results["ShotVfxConfig.lua"] = s

# ---------------------------------------------------------------- ShotVfx
s = load("ShotVfx.lua")
s = patch(s, "\t\tvfx:Ring(center, radius, color) -> boolean\n",
          "\t\tvfx:Ring(center, radius, color) -> boolean\n"
          "\t\tvfx:Globs(position, direction, color, count, scale?, speed?, spread?) -> number   -- (VFX audit)\n", "vfx header")
s = patch(s, "\tRing: (self: ShotVfx, center: Vector3, radius: number, color: Color3) -> boolean,\n",
          "\tRing: (self: ShotVfx, center: Vector3, radius: number, color: Color3) -> boolean,\n"
          "\tGlobs: (self: ShotVfx, position: Vector3, direction: Vector3, color: Color3, count: number, scale: number?, speed: { number }?, spread: number?) -> number,\n",
          "vfx type")
s = patch(s, "------------------------------------------------------------------------------------------------\n-- Frame step\n",
          part("vfx_globs.lua") + "------------------------------------------------------------------------------------------------\n-- Frame step\n",
          "vfx globs")
results["ShotVfx.lua"] = s

# ---------------------------------------------------------------- ProjectileRenderer
s = load("ProjectileRenderer.lua")
s = patch(s, "\tfireball (ink core, fire, smoke, sparks, ink globs, shockwave ring, light flash) and fires\n",
          "\tfireball (fire, smoke, sparks, white-hot flash, light; since the VFX audit of 2026-10-09 its ink is the pack's\n"
          "\tburst, not an ink core sphere, plain globs and a ring) and fires\n", "pr header 1")
s = patch(s, "\t:PlayInkSet(position, direction, color, set, scale?, range?) and :FieldInk(key, position, radius, color, preset).\n]]",
          "\t:PlayInkSet(position, direction, color, set, scale?, range?) and :FieldInk(key, position, radius, color, preset).\n"
          "\t(VFX audit, 2026-10-09, FXController's recipes) :PlayInkSplat(position, normal, color, size, body?) and\n"
          "\t:PlayInkGlobs(position, direction, color, count, scale?, speed?, spread?); big impacts of one ink at one spot\n"
          "\twithin half a second are drawn once; :PlayBurst draws the pack's ink burst (no sphere).\n]]", "pr header 2")
s = patch(s, "\tGlobs: ParticleEmitter,\n\tRing: ParticleEmitter,\n\tLight: PointLight,\n\tFreeAt: number,\n",
          "\tLight: PointLight,\n\tFreeAt: number,\n", "pr explosion type")
s = patch(s, "function ProjectileRenderer:PlayImpact(position: Vector3, normal: Vector3, color: Color3, size: number)\n",
          part("pr_dedupe.lua") + "function ProjectileRenderer:PlayImpact(position: Vector3, normal: Vector3, color: Color3, size: number)\n",
          "pr dedupe")
s = patch(s, "\tcounters.Impacts += 1\n\tgetVfx():Impact(position, normal, color, math.max(size, 0.5), impactBody ~= nil)\n",
          "\tcounters.Impacts += 1\n"
          "\tlocal drawn = math.max(size, 0.5)\n"
          "\tif repeatsBigImpact(position, drawn, color) then\n"
          "\t\treturn -- (VFX audit) the same big splash was just drawn here\n"
          "\tend\n"
          "\tgetVfx():Impact(position, normal, color, drawn, impactBody ~= nil)\n", "pr playimpact")
s = between(s, "-- Chat 12: a spherical ink explosion of `radius` studs (blaster bursts).\n",
            "local function stepBursts(dt: number)\n",
            "-- Chat 12: an ink explosion of `radius` studs (blaster bursts). (VFX audit, 2026-10-09) the pack's ink burst (swirl,\n"
            "-- splat, sparks, specks + globs) instead of the old solid ink sphere.\n"
            "function ProjectileRenderer:PlayBurst(position: Vector3, color: Color3, radius: number)\n"
            "\tif typeof(position) ~= \"Vector3\" or typeof(color) ~= \"Color3\" or type(radius) ~= \"number\" then\n"
            "\t\terror(\"ProjectileRenderer:PlayBurst: expected (Vector3, Color3, number)\", 2)\n"
            "\tend\n"
            "\tcounters.Bursts += 1\n"
            "\tlocal size = math.max(radius, 0.5)\n"
            "\tif not repeatsBigImpact(position, size, color) then\n"
            "\t\tgetVfx():Impact(position, Vector3.yAxis, color, size, true)\n"
            "\tend\n"
            "end\n\n", "pr playburst")
s = between(s, "\t\tGlobs = newEmitter(core, \"Globs\", {\n", "\t\tLight = light,\n\t\tFreeAt = -math.huge,\n", "", "pr explosion emitters")
s = patch(s, "\tgetVfx():Impact(position, Vector3.yAxis, color, size, true)\n"
             "\t-- The ink core and a white-hot flash sphere (the impact bursts' sphere animation).\n"
             "\tProjectileRenderer:PlayBurst(position, color, size * 0.55)\n",
          "\tif not repeatsBigImpact(position, size, color) then\n"
          "\t\tgetVfx():Impact(position, Vector3.yAxis, color, size, true)\n"
          "\tend\n"
          "\t-- (VFX audit, 2026-10-09) the old solid ink core sphere is gone (the ink is the burst above); the fireball keeps\n"
          "\t-- its white-hot flash sphere (the impact bursts' sphere animation).\n", "pr explosion core")
s = patch(s, "\tfx.Globs.Color = ColorSequence.new(color)\n"
             "\tfx.Globs.Speed = NumberRange.new(22 * k, 40 * k)\n"
             "\tfx.Globs:Emit(14)\n"
             "\tfx.Ring.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.35))\n"
             "\tfx.Ring.Size = numbers({ { 0, 2 }, { 1, size * 2.2 } })\n"
             "\tfx.Ring:Emit(1)\n", "", "pr explosion emits")
s = patch(s, "function ProjectileRenderer:GetStats(): Stats\n", part("pr_api.lua") + "function ProjectileRenderer:GetStats(): Stats\n", "pr api")
results["ProjectileRenderer.lua"] = s

# ---------------------------------------------------------------- FXConfig
s = load("FXConfig.lua")
s = patch(s, "\tOwner: Chat 19.\n]]",
          "\t(VFX audit, 2026-10-09, the user: change every old VFX to the new style) Recipes draw their ink through `Ink`\n"
          "\tlines (InkLine: ProjectileRenderer's ink VFX, the commSplats2 pack look); their `Lines` keep soft mists only,\n"
          "\tand the coin drop's gold (reference/vfx_audit/CHANGES.md).\n"
          "\tOwner: Chat 19.\n]]", "fxc header")
s = patch(s, "export type Recipe = {\n\tLines: { EmitLine },\n",
          part("fx_types.lua") + "export type Recipe = {\n\tLines: { EmitLine },\n"
          "\tInk: { InkLine }?, -- (VFX audit) the new ink look, played after Lines\n", "fxc types")
s = between(s, "\t\tPaintImpactBig = {\n", "\t\t-- Super Jump launch / landing (Chat 13)", part("fx_recipes.lua"), "fxc recipes")
results["FXConfig.lua"] = s

# ---------------------------------------------------------------- FXController
s = load("FXController.lua")
s = patch(s, "-- Plays a recipe; returns false when culled (distance / budget / quality).\nlocal function playRecipe(",
          part("fx_playink.lua") + "-- Plays a recipe; returns false when culled (distance / budget / quality).\nlocal function playRecipe(",
          "fx playink")
s = patch(s, "\tif recipe.Sound and not options.Silent then\n",
          part("fx_playrecipe_ink.lua") + "\tif recipe.Sound and not options.Silent then\n", "fx recipe ink")
results["FXController.lua"] = s

# ---------------------------------------------------------------- SpecialVisuals
s = load("SpecialVisuals.lua")
s = patch(s, "\t  * Tidal Slam \"Impact\": an expanding ink shockwave ring to the blast radius + a flash.\n",
          "\t  * Tidal Slam \"Impact\": an expanding ink shockwave ring to the blast radius + a flash. (VFX audit, 2026-10-09)\n"
          "\t    With effects.Spray the shockwave is the pack's swirl ring lying flat, as wide as the blast.\n", "sv header 1")
s = patch(s, "\t    and fading like InkTempestSim.VisualScale, with falling rain streaks (ParticleEmitter);\n",
          "\t    and fading like InkTempestSim.VisualScale, with falling rain (ParticleEmitter; since the VFX audit the\n"
          "\t    pack's teardrops, ShotVfxConfig.Emitters.RainDrops);\n", "sv header 2")
s = patch(s, "\t\tlocal part = newPart(Enum.PartType.Cylinder, \"SlamShockwave\", self._folder)\n"
             "\t\tpart.Color = color\n"
             "\t\tpart.Material = Enum.Material.Neon\n"
             "\t\ttable.insert(self._shockwaves, { Part = part, Center = position, Radius = radius, Age = 0 })\n",
          "\t\tlocal spray = if self._effects ~= nil then self._effects.Spray else nil\n"
          "\t\tif spray ~= nil then\n"
          "\t\t\t-- (VFX audit, 2026-10-09) the shockwave: the pack's swirl ring lying flat, as wide as the blast\n"
          "\t\t\tlocal slam = ShotVfxConfig.Slam\n"
          "\t\t\tspray(position + Vector3.new(0, 0.3, 0), Vector3.yAxis, color, \"JumpRipple\", math.min(radius * 2 / slam.SwirlSpan, slam.MaxScale), nil)\n"
          "\t\telse\n"
          "\t\t\tlocal part = newPart(Enum.PartType.Cylinder, \"SlamShockwave\", self._folder)\n"
          "\t\t\tpart.Color = color\n"
          "\t\t\tpart.Material = Enum.Material.Neon\n"
          "\t\t\ttable.insert(self._shockwaves, { Part = part, Center = position, Radius = radius, Age = 0 })\n"
          "\t\tend\n", "sv slam")
s = between(s, "\tlocal emitter = Instance.new(\"ParticleEmitter\")\n\temitter.Name = \"RainStreaks\"\n",
            "\temitter.Parent = rainPart\n",
            "\t-- (VFX audit, 2026-10-09) the pack's teardrops fall from the cloud (ShotVfxConfig.Emitters.RainDrops)\n"
            "\tlocal drops = (ShotVfxConfig.Emitters :: any).RainDrops\n"
            "\tlocal emitter = Instance.new(\"ParticleEmitter\")\n"
            "\temitter.Name = \"RainStreaks\"\n"
            "\temitter.Texture = drops.Texture\n"
            "\temitter.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.14))\n"
            "\temitter.LightEmission = drops.LightEmission\n"
            "\temitter.LightInfluence = drops.LightInfluence\n"
            "\temitter.Brightness = drops.Brightness\n"
            "\temitter.Orientation = (Enum.ParticleOrientation :: any)[drops.Orientation]\n"
            "\temitter.EmissionDirection = (Enum.NormalId :: any)[drops.EmissionDirection]\n"
            "\temitter.Speed = NumberRange.new(drops.Speed[1], drops.Speed[2])\n"
            "\temitter.Lifetime = NumberRange.new(drops.Lifetime[1], drops.Lifetime[2])\n"
            "\temitter.Rotation = NumberRange.new(drops.Rotation[1], drops.Rotation[2])\n"
            "\temitter.Rate = ShotVfxConfig.Rain.DropRate\n"
            "\temitter.Size = numbers(drops.Size)\n"
            "\temitter.Squash = numbers(drops.Squash)\n"
            "\temitter.Transparency = numbers(drops.Transparency)\n"
            "\temitter.SpreadAngle = Vector2.new(drops.SpreadAngle[1], drops.SpreadAngle[2])\n"
            "\temitter.Shape = Enum.ParticleEmitterShape.Box\n"
            "\temitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume\n", "sv rain")
s = patch(s, "local function buildCloud(",
          "-- NumberSequence from { time, value, envelope? } points.\n"
          "local function numbers(points: { { number } }): NumberSequence\n"
          "\tlocal keypoints = {}\n"
          "\tfor _, point in points do\n"
          "\t\ttable.insert(keypoints, NumberSequenceKeypoint.new(point[1], point[2], point[3] or 0))\n"
          "\tend\n"
          "\treturn NumberSequence.new(keypoints)\n"
          "end\n\n"
          "local function buildCloud(", "sv numbers")
results["SpecialVisuals.lua"] = s

# ---------------------------------------------------------------- BombVisuals / SubSpecialController
s = load("BombVisuals.lua")
s = patch(s, "\tRing: ((center: Vector3, radius: number, color: Color3) -> ())?,\n}\n",
          "\tRing: ((center: Vector3, radius: number, color: Color3) -> ())?,\n"
          "\t-- (VFX audit, 2026-10-09) a ShotVfxConfig.Sets set at a spot (the slam's swirl ripple)\n"
          "\tSpray: ((position: Vector3, direction: Vector3, color: Color3, set: string, scale: number, range: number?) -> ())?,\n"
          "}\n", "bv effects type")
results["BombVisuals.lua"] = s

s = load("SubSpecialController.lua")
s = patch(s, "\t\tRing = function(center: Vector3, radius: number, color: Color3)\n\t\t\tProjectileRenderer:PlayInkRing(center, radius, color)\n\t\tend,\n\t}\n",
          "\t\tRing = function(center: Vector3, radius: number, color: Color3)\n\t\t\tProjectileRenderer:PlayInkRing(center, radius, color)\n\t\tend,\n"
          "\t\t-- (VFX audit, 2026-10-09) the slam's swirl ripple\n"
          "\t\tSpray = function(position: Vector3, direction: Vector3, color: Color3, set: string, scale: number, range: number?)\n"
          "\t\t\tProjectileRenderer:PlayInkSet(position, direction, color, set, scale, range)\n"
          "\t\tend,\n\t}\n", "ssc spray")
results["SubSpecialController.lua"] = s

os.makedirs(OUT, exist_ok=True)
for name, text in results.items():
    with open(os.path.join(OUT, name), "w") as f:
        f.write(text)
    print("wrote", name)
