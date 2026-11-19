# Re-applies the paint-match colour fix of 2026-10-09 to fresh sources.
#   python3 -I apply_color.py <pulled sources dir> <out dir>
# Sources: ShotVfxConfig.lua, ShotVfx.lua, SpecialVisuals.lua. Every anchor must match exactly once.
import os
import sys

SRC, OUT = sys.argv[1], sys.argv[2]


def load(name):
    with open(os.path.join(SRC, name)) as f:
        return f.read()


def patch(text, anchor, replacement, label):
    count = text.count(anchor)
    if count != 1:
        raise SystemExit("%s: anchor found %d times:\n%s" % (label, count, anchor[:200]))
    return text.replace(anchor, replacement)


results = {}

# ---------------------------------------------------------------- ShotVfxConfig
s = load("ShotVfxConfig.lua")
s = patch(s, "\tOwner: shot VFX (reference/shot_vfx/CHANGES.md).\n]]",
          "\t(paint match, 2026-10-09) every ink colour is drawn like the ground paint renders (PaintLook; reference/vfx_color).\n"
          "\tOwner: shot VFX (reference/shot_vfx/CHANGES.md).\n]]", "cfg header")
s = patch(s,
          "\t\t-- the pack's 7.72 washed every ink out to white (its own pink went near white too), and its LightInfluence\n"
          "\t\t-- 0.55 let the sun (Lighting.Brightness 3 on the maps) push tangerine to pale yellow (playtests): mostly\n"
          "\t\t-- unlit, at 1, the trail keeps the ink's colour in sun and shade\n"
          "\t\tBrightness = 1,\n"
          "\t\tLightEmission = 0.1,\n"
          "\t\tLightInfluence = 0.15,\n",
          "\t\t-- the pack's 7.72 washed every ink out to white (its own pink went near white too), and its LightInfluence\n"
          "\t\t-- 0.55 let the sun (Lighting.Brightness 3 on the maps) push tangerine to pale yellow (playtests). (paint\n"
          "\t\t-- match, 2026-10-09) 1 / 0.15 + LightEmission 0.1 still drew it paler and brighter than the paint (blue by\n"
          "\t\t-- 34/255, measured): now unlit in the paint's colour (ShotVfx.paintTint, Brightness x PaintLook.Scale)\n"
          "\t\tBrightness = 1,\n"
          "\t\tLightEmission = 0,\n"
          "\t\tLightInfluence = 0,\n", "cfg trail lighting")
s = patch(s,
          "\t\t-- head (newest) -> tail: { time, mix toward white, value scale } of the shooter's ink\n"
          "\t\tColor = { { 0, 0.06, 1 }, { 0.35, 0.02, 1 }, { 1, 0, 0.88 } },\n",
          "\t\t-- head (newest) -> tail: { time, mix toward white, value scale } of the paint tint (PaintLook)\n"
          "\t\tColor = { { 0, 0, 1 }, { 0.35, 0, 1 }, { 1, 0, 0.88 } },\n", "cfg trail colour")
s = patch(s,
          "\t\tMaxDrips = 14,\n\t\tBrightness = 1,\n\t\tLightEmission = 0.1,\n\t\tLightInfluence = 0.15,\n\t\tMaxLive = 12,\n",
          "\t\tMaxDrips = 14,\n\t\t-- (paint match) the trail's look: unlit, the paint's colour (Brightness x PaintLook.Scale)\n"
          "\t\tBrightness = 1,\n\t\tLightEmission = 0,\n\t\tLightInfluence = 0,\n\t\tMaxLive = 12,\n", "cfg beam")
s = patch(s,
          "\t\t\t\t-- the trail's lighting: mostly unlit, so the ink keeps its colour in sun and shade\n"
          "\t\t\t\tBrightness = 1,\n\t\t\t\tLightEmission = 0.1,\n\t\t\t\tLightInfluence = 0.15,\n",
          "\t\t\t\t-- the trail's look (paint match): unlit, the paint's colour (Brightness x PaintLook.Scale)\n"
          "\t\t\t\tBrightness = 1,\n\t\t\t\tLightEmission = 0,\n\t\t\t\tLightInfluence = 0,\n", "cfg column")
s = patch(s,
          "\t-- Impact particles' colour over their life: { time, mix toward white, value scale } of the ink. The ground paint\n"
          "\t-- renders lighter and less saturated than the raw ink (tangerine #ff8a14 shows ~(220, 155, 60) on the maps),\n"
          "\t-- so the splats carry a little white too.\n"
          "\tParticleColor = { { 0, 0.22, 1 }, { 0.5, 0.16, 1 }, { 1, 0.14, 1 } },\n",
          "\t-- (paint match, 2026-10-09; the user: \"fix the colors of the impact to match the paint that lands on the ground,\n"
          "\t-- and if the trail isn't the same\") How the ground paint renders, measured in Edit under the maps' Lighting for\n"
          "\t-- all 10 team inks (reference/vfx_color): PaintRenderer's paint is a lit Texture and, in linear light, shows\n"
          "\t-- Gain x ink + Lift per channel (the sun, and a bluish sky that lifts blue most). Every ink-coloured particle,\n"
          "\t-- trail and beam is drawn unlit with tint = (Gain x ink + Lift) / Scale and Brightness x Scale, so it renders\n"
          "\t-- like the paint whatever the team's ink (ShotVfx.paintTint): each channel within 4-14/255 of the paint, where\n"
          "\t-- the old white mix (+14..22 %) was off by 20-45 and washed blue out to pastel.\n"
          "\tPaintLook = {\n"
          "\t\tGain = { 1.183, 1.366, 1.882 },\n"
          "\t\tLift = { 0, 0.0043, 0.0224 },\n"
          "\t\tScale = 2, -- Brightness multiplier: the largest Gain + Lift, rounded up (tints stay <= 1)\n"
          "\t},\n"
          "\t-- Impact particles' colour over their life: { time, mix toward white, value scale } of the paint tint.\n"
          "\tParticleColor = { { 0, 0, 1 }, { 1, 0, 1 } },\n", "cfg paintlook")
results["ShotVfxConfig.lua"] = s

# ---------------------------------------------------------------- ShotVfx
s = load("ShotVfx.lua")
s = patch(s, "\tPure helpers (specs): sequence, inkSequence, scaleFor, bucketFor, coneDirection, scaleCount.\n",
          "\tPure helpers (specs): sequence, inkSequence, scaleFor, bucketFor, coneDirection, scaleCount, paintTint.\n"
          "\t(paint match, 2026-10-09) Every ink colour (particles, trails, ribbons, field beams) is the paint tint\n"
          "\t(ShotVfxConfig.PaintLook) at Brightness x PaintLook.Scale, unlit: it renders like the ground paint.\n", "vfx header")
s = patch(s, "local CFG = ShotVfxConfig\n", "local CFG = ShotVfxConfig\nlocal PAINT = CFG.PaintLook\n", "vfx paint local")
s = patch(s, "-- The impact's scale (x the pack's size) for a PlayImpact size (paint radius, studs).\n",
          "-- (paint match, 2026-10-09) The tint an unlit effect needs (at Brightness x PaintLook.Scale) to render like the ground\n"
          "-- paint of ink `color`: (Gain x ink + Lift) / Scale per channel in linear light, back to sRGB.\n"
          "function ShotVfx.paintTint(color: Color3): Color3\n"
          "\tlocal channels = { color.R, color.G, color.B }\n"
          "\tfor index, value in channels do\n"
          "\t\tlocal linear = if value <= 0.04045 then value / 12.92 else ((value + 0.055) / 1.055) ^ 2.4\n"
          "\t\tlocal painted = math.clamp((linear * PAINT.Gain[index] + PAINT.Lift[index]) / PAINT.Scale, 0, 1)\n"
          "\t\tchannels[index] = if painted <= 0.0031308 then painted * 12.92 else 1.055 * painted ^ (1 / 2.4) - 0.055\n"
          "\tend\n"
          "\treturn Color3.new(channels[1], channels[2], channels[3])\n"
          "end\n\n"
          "-- The impact's scale (x the pack's size) for a PlayImpact size (paint radius, studs).\n", "vfx painttint")
s = patch(s, "\temitter.Brightness = if fallback ~= nil and fallback.Brightness then fallback.Brightness else spec.Brightness\n",
          "\temitter.Brightness = (if fallback ~= nil and fallback.Brightness then fallback.Brightness else spec.Brightness) * PAINT.Scale\n",
          "vfx emitter brightness")
s = patch(s, "\temitter.Color = ShotVfx.inkSequence(color, CFG.ParticleColor)\n",
          "\temitter.Color = ShotVfx.inkSequence(ShotVfx.paintTint(color), CFG.ParticleColor)\n", "vfx emitter colour")
s = patch(s, "\tlocal created = ShotVfx.inkSequence(color, TRAIL.Color)\n",
          "\tlocal created = ShotVfx.inkSequence(ShotVfx.paintTint(color), TRAIL.Color)\n", "vfx trail colour")
s = patch(s, "\ttrail.Brightness = TRAIL.Brightness\n", "\ttrail.Brightness = TRAIL.Brightness * PAINT.Scale\n", "vfx trail brightness")
s = patch(s, "\t\t\tbeam.Brightness = BEAM.Brightness\n", "\t\t\tbeam.Brightness = BEAM.Brightness * PAINT.Scale\n", "vfx beam brightness")
s = patch(s, "\t\tbeam.Brightness = look.Column.Brightness\n", "\t\tbeam.Brightness = look.Column.Brightness * PAINT.Scale\n", "vfx column brightness")
s = patch(s,
          "\t\tlocal inkColors = ShotVfx.inkSequence(color, CFG.ParticleColor)\n"
          "\t\tfor _, emitter in f.Emitters do\n"
          "\t\t\temitter.Color = inkColors\n"
          "\t\tend\n"
          "\t\tfor index, beam in f.Beams do\n"
          "\t\t\tlocal white = look.Column.Beams[index].White\n"
          "\t\t\tbeam.Color = ColorSequence.new(color:Lerp(WHITE, white), color:Lerp(WHITE, math.min(1, white + 0.25)))\n"
          "\t\tend\n",
          "\t\tlocal tint = ShotVfx.paintTint(color)\n"
          "\t\tlocal inkColors = ShotVfx.inkSequence(tint, CFG.ParticleColor)\n"
          "\t\tfor _, emitter in f.Emitters do\n"
          "\t\t\temitter.Color = inkColors\n"
          "\t\tend\n"
          "\t\tfor index, beam in f.Beams do\n"
          "\t\t\tlocal white = look.Column.Beams[index].White\n"
          "\t\t\tbeam.Color = ColorSequence.new(tint:Lerp(WHITE, white), tint:Lerp(WHITE, math.min(1, white + 0.25)))\n"
          "\t\tend\n", "vfx field colours")
results["ShotVfx.lua"] = s

# ---------------------------------------------------------------- SpecialVisuals (the Tempest rain)
s = load("SpecialVisuals.lua")
s = patch(s, "local BombVisuals = require(script.Parent.BombVisuals)\n",
          "local BombVisuals = require(script.Parent.BombVisuals)\n"
          "local ShotVfx = require(script.Parent.Parent.Parent.Rendering.ProjectileRenderer.ShotVfx) -- (paint match) paintTint\n",
          "sv require")
s = patch(s, "\temitter.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.14))\n",
          "\temitter.Color = ColorSequence.new(ShotVfx.paintTint(color)) -- (paint match) like the paint it lands on\n", "sv rain colour")
s = patch(s, "\temitter.Brightness = drops.Brightness\n",
          "\temitter.Brightness = drops.Brightness * ShotVfxConfig.PaintLook.Scale\n", "sv rain brightness")
results["SpecialVisuals.lua"] = s

os.makedirs(OUT, exist_ok=True)
for name, text in results.items():
    with open(os.path.join(OUT, name), "w") as f:
        f.write(text)
    print("wrote", name)
