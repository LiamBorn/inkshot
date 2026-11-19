# Squid-mode VFX (2026-10-08): re-applies the change to freshly pulled Studio sources.
#   python3 -I apply_squid.py <pulled sources dir> <out dir>
# Every anchor must match exactly the expected number of times (1 unless noted), or nothing is written.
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


def patch(text, anchor, replacement, label, times=1):
    count = text.count(anchor)
    if count != times:
        raise SystemExit("%s: anchor found %d times (want %d):\n%s" % (label, count, times, anchor[:300]))
    return text.replace(anchor, replacement)


OLD_FORM = """		-- Kid <-> squid swap (form pop) at the character: a small splash up + a ripple on the ground.
		FormSplash = {
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "Muzzle", Scale = 0.62, Direction = "Up" },
				{ Kind = "Set", Set = "JumpRipple", Scale = 0.62, Direction = "Up", Ground = true },
			},
		},
		-- Diving into / popping out of own ink (local player: MovementController Dived / Emerged).
		DiveSplash = {
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "Muzzle", Scale = 0.4, Direction = "Up" },
				{ Kind = "Set", Set = "JumpRipple", Scale = 0.62, Direction = "Up", Ground = true },
			},
		},
"""

OLD_WAKE = """		-- Swim / wall-swim wake: little teardrops kicked up behind the squid.
		SwimWake = {
			Lines = {},
			Ink = {
				{ Kind = "Set", Set = "Wake", Scale = 1.1, Direction = "Back" },
			},
		},
"""

OLD_HANDLERS_VISUAL = """	local position = anchorOf(id)
	if position == nil then
		return
	end
	if playRecipe("FormSplash", position, { Color = combatantColor(id) or COLORS.Neutral }) then
		play(FeedbackMap.formCue(form), position, 0.5)
	end
end
"""
NEW_HANDLERS_VISUAL = """	local position = anchorOf(id)
	if position == nil then
		return
	end
	local options: PlayOptions = {
		Color = combatantColor(id) or COLORS.Neutral,
		Scale = if form == "Kid" then SQUID_KID_SCALE else nil,
	}
	if playSquidSplash("FormSplash", position, state.Velocity, options) then
		play(FeedbackMap.formCue(form), position, 0.5)
	end
end
"""

OLD_LOCAL = """	play(FeedbackMap.formCue(form), nil, 0.8)
	local feet = localFeet()
	if feet then
		playRecipe("FormSplash", feet + Vector3.new(0, 1.2, 0), { Color = localColor(), Local = true })
	end
end

local function onLocalDived()
	local feet = localFeet()
	local speed = localVelocity().Magnitude / 4 -- m/s for the INKWAVE volume curve
	play("SwimSplash", nil, 0.5 * math.min(1, 0.55 + speed / 16))
	if feet then
		playRecipe("DiveSplash", feet, { Color = localColor(), Local = true })
	end
end

local function onLocalEmerged()
	localEmergedAt = os.clock()
	local feet = localFeet()
	if feet then
		playRecipe("DiveSplash", feet, { Color = localColor(), Local = true, Scale = 0.7 })
	end
end

local function onLocalLedgePopped()
	play("SwimSplash", nil, 0.45)
	local feet = localFeet()
	if feet then
		playRecipe("DiveSplash", feet, { Color = localColor(), Local = true })
	end
end
"""
NEW_LOCAL = """	play(FeedbackMap.formCue(form), nil, 0.8)
	local feet = localFeet()
	if feet then
		playSquidSplash("FormSplash", feet, localVelocity(), {
			Color = localColor(),
			Local = true,
			Scale = if form == "Kid" then SQUID_KID_SCALE else nil,
		})
	end
end

local function onLocalDived()
	local feet = localFeet()
	local speed = localVelocity().Magnitude / 4 -- m/s for the INKWAVE volume curve
	play("SwimSplash", nil, 0.5 * math.min(1, 0.55 + speed / 16))
	if feet then
		playSquidSplash("DiveSplash", feet, localVelocity(), { Color = localColor(), Local = true })
	end
end

local function onLocalEmerged()
	localEmergedAt = os.clock()
	local feet = localFeet()
	if feet then
		playSquidSplash("DiveSplash", feet, localVelocity(), { Color = localColor(), Local = true, Scale = 0.7 })
	end
end

local function onLocalLedgePopped()
	play("SwimSplash", nil, 0.45)
	local feet = localFeet()
	if feet then
		playSquidSplash("DiveSplash", feet, localVelocity(), { Color = localColor(), Local = true })
	end
end
"""

OLD_SWIM = """	local direction = if velocity.Magnitude > 1e-3 then velocity.Unit else Vector3.zAxis
	playRecipe("SwimWake", feet, { Color = localColor(), Direction = direction, Local = true })
end
"""
NEW_SWIM = """	playWake(feet, velocity, localColor(), true)
end
"""

OLD_REMOTE = """				local direction = if state.Velocity.Magnitude > 1e-3 then state.Velocity.Unit else Vector3.zAxis
				playRecipe("SwimWake", entry.Position, {
					Color = combatantColor(state.Id) or COLORS.Neutral,
					Direction = direction,
				})
"""
NEW_REMOTE = """				playWake(entry.Position, state.Velocity, combatantColor(state.Id) or COLORS.Neutral, false)
"""

OLD_PLAYINK = """	local color = options.Color
	local scale = (line.Scale or 1) * (options.Scale or 1)
	local kind = line.Kind
"""
NEW_PLAYINK = """	if line.Chance ~= nil and rng:NextNumber() >= line.Chance then
		return -- (squid VFX) a line drawn on a share of the plays (per-frame wakes)
	end
	local color = options.Color
	local scale = (line.Scale or 1) * (options.Scale or 1)
	local kind = line.Kind
"""

CHANGES = {
    "ShotVfxConfig.lua": [
        ("\t(paint match, 2026-10-09) every ink colour is drawn like the ground paint renders (PaintLook; reference/vfx_color).\n",
         "\t(paint match, 2026-10-09) every ink colour is drawn like the ground paint renders (PaintLook; reference/vfx_color).\n"
         "\t(squid, 2026-10-08) entering squid mode, diving, popping out and swimming: SwirlSheen / InkBubbles, the\n"
         "\tDiveRipple / Bubbles sets, Sheen (reference/squid_vfx/CHANGES.md).\n",
         "cfg header"),
        ("\tSpeedScales: boolean?, -- emit speed grows with the impact's size (sprays); off for the still splats\n",
         "\tSpeedScales: boolean?, -- emit speed grows with the impact's size (sprays); off for the still splats\n"
         "\tSheen: number?, -- (squid) mix of the paint tint toward white (0..1): pale highlights on a squid's own ink\n",
         "cfg Sheen type"),
        ("\t} :: { [string]: EmitterSpec },\n", part("cfg_emitters.lua") + "\t} :: { [string]: EmitterSpec },\n", "cfg emitters"),
        ("\t\tSputter = { \"MuzzleDrops\" }, -- an empty trigger's dry sputter\n",
         "\t\tSputter = { \"MuzzleDrops\" }, -- an empty trigger's dry sputter\n"
         "\t\t-- (squid, 2026-10-08) FXController's FormSplash / DiveSplash / SwimWake\n"
         "\t\tDiveRipple = { \"SwirlSheen\" }, -- the pale swirl ring on a squid's own ink\n"
         "\t\tBubbles = { \"InkBubbles\" }, -- little bubble rings popping where a squid dives\n",
         "cfg sets"),
    ],
    "ShotVfx.lua": [
        ("\t(paint match, 2026-10-09) Every ink colour (particles, trails, ribbons, field beams) is the paint tint\n"
         "\t(ShotVfxConfig.PaintLook) at Brightness x PaintLook.Scale, unlit: it renders like the ground paint.\n",
         "\t(paint match, 2026-10-09) Every ink colour (particles, trails, ribbons, field beams) is the paint tint\n"
         "\t(ShotVfxConfig.PaintLook) at Brightness x PaintLook.Scale, unlit: it renders like the ground paint.\n"
         "\t(squid, 2026-10-08) an emitter's Sheen mixes that tint toward white (pale rings on a squid's own ink); Globs'\n"
         "\t`land` ends each glob where it falls back through the surface it burst out of.\n",
         "header"),
        ("\t\tvfx:Globs(position, direction, color, count, scale?, speed?, spread?) -> number   -- (VFX audit)\n",
         "\t\tvfx:Globs(position, direction, color, count, scale?, speed?, spread?, land?) -> number   -- (VFX audit)\n",
         "api"),
        ("\temitter.Color = ShotVfx.inkSequence(ShotVfx.paintTint(color), CFG.ParticleColor)\n",
         "\tlocal tint = ShotVfx.paintTint(color)\n"
         "\tif spec.Sheen ~= nil then\n"
         "\t\ttint = tint:Lerp(WHITE, spec.Sheen) -- (squid) a pale highlight on the ink\n"
         "\tend\n"
         "\temitter.Color = ShotVfx.inkSequence(tint, CFG.ParticleColor)\n",
         "sheen"),
        ("-- `count` ink-mesh globs thrown from `position` in a cone around `direction`; `scale` sizes them (speed x sqrt).\n"
         "function Methods.Globs(self: Self, position: Vector3, direction: Vector3, color: Color3, count: number, scale: number?, speed: { number }?, spread: number?): number\n",
         "-- `count` ink-mesh globs thrown from `position` in a cone around `direction`; `scale` sizes them (speed x sqrt).\n"
         "-- (squid, 2026-10-08) `land`: `direction` is a surface's normal and each glob ends where it falls back through it.\n"
         "function Methods.Globs(self: Self, position: Vector3, direction: Vector3, color: Color3, count: number, scale: number?, speed: { number }?, spread: number?, land: boolean?): number\n",
         "globs signature"),
        ("\tfor _ = 1, total do\n\t\tspawnBlob(self, position, axis, color, scale or 1, nil, look)\n\tend\n",
         "\tlocal plane = if land == true then axis else nil\n"
         "\tfor _ = 1, total do\n\t\tspawnBlob(self, position, axis, color, scale or 1, plane, look)\n\tend\n",
         "globs land"),
    ],
    "ProjectileRenderer.lua": [
        ("-- (VFX audit) `count` ink-mesh globs thrown from `position` around `direction` (death bursts).\n"
         "function ProjectileRenderer:PlayInkGlobs(position: Vector3, direction: Vector3, color: Color3, count: number, scale: number?, speed: { number }?, spread: number?)\n",
         "-- (VFX audit) `count` ink-mesh globs thrown from `position` around `direction` (death bursts). (squid, 2026-10-08)\n"
         "-- `land`: `direction` is a surface's normal, and each glob ends where it falls back into it (squid splashes).\n"
         "function ProjectileRenderer:PlayInkGlobs(position: Vector3, direction: Vector3, color: Color3, count: number, scale: number?, speed: { number }?, spread: number?, land: boolean?)\n",
         "globs signature"),
        ("\tgetVfx():Globs(position, direction, color, count, scale, speed, spread)\n",
         "\tgetVfx():Globs(position, direction, color, count, scale, speed, spread, land == true)\n",
         "globs call"),
    ],
    "FXConfig.lua": [
        ("\tand the coin drop's gold (reference/vfx_audit/CHANGES.md).\n",
         "\tand the coin drop's gold (reference/vfx_audit/CHANGES.md).\n"
         "\t(squid VFX, 2026-10-08, the user's reference video) FormSplash / DiveSplash: a burst of ink globs, pale swirl\n"
         "\trings and bubbles on the squid's ink; SwimWake rings and globs on floor ink, WallWake the teardrops\n"
         "\t(reference/squid_vfx/CHANGES.md).\n",
         "header"),
        ("\tDripStyle: string?, -- Kind \"Drip\": ShotVfxConfig.DripStyles\n",
         "\tDripStyle: string?, -- Kind \"Drip\": ShotVfxConfig.DripStyles\n"
         "\tLand: boolean?, -- (squid) Kind \"Globs\": they end where they fall back through the surface they burst out of\n"
         "\tChance: number?, -- (squid) the share of plays that draw this line (0..1; nil = every play)\n",
         "inkline type"),
        (OLD_FORM, part("fx_recipes.lua"), "form + dive recipes"),
        (OLD_WAKE, part("fx_wake.lua"), "wake recipes"),
    ],
    "FXController.lua": [
        ("local EMERGE_DRIP_INTERVAL = 0.1\n",
         "local EMERGE_DRIP_INTERVAL = 0.1\n"
         "-- (squid VFX, 2026-10-08) a squid's splash lies on its ink: the floor this far under it, else a wall this far around\n"
         "local SQUID_FLOOR_REACH = 3.5\n"
         "local SQUID_WALL_REACH = 4\n"
         "local SQUID_KID_SCALE = 0.6 -- back to kid form: a smaller splash than the dive\n"
         "local LOCAL_SPLASH_GAP = 0.15 -- seconds: one local squid splash per moment\n"
         "local SQUID_NEAR = 40 -- studs: other players' squid splashes throw all their globs this close, fewer further out\n"
         "local SQUID_FAR_GLOBS = 0.3 -- ... down to this share at the tier's EffectDistance\n"
         "local WALL_PROBES = {\n"
         "\tVector3.xAxis,\n\t-Vector3.xAxis,\n\tVector3.zAxis,\n\t-Vector3.zAxis,\n"
         "\tVector3.new(1, 0, 1).Unit,\n\tVector3.new(1, 0, -1).Unit,\n\tVector3.new(-1, 0, 1).Unit,\n\tVector3.new(-1, 0, -1).Unit,\n"
         "}\n",
         "constants"),
        ("local lastEmergeDrip = -math.huge\n",
         "local lastEmergeDrip = -math.huge\n"
         "local lastLocalSplashAt = -math.huge -- (squid VFX) the last local FormSplash / DiveSplash\n",
         "state"),
        ("\tNoShake: boolean?,\n}\n",
         "\tNoShake: boolean?,\n"
         "\tSurface: boolean?, -- (squid VFX) the position is on its surface already (Normal = its normal): no floor raycast\n"
         "\tCount: number?, -- (squid VFX) multiplies the Ink lines' glob counts only (far remote splashes)\n"
         "}\n",
         "options"),
        (OLD_PLAYINK, NEW_PLAYINK, "chance"),
        ("\t\t\tlocal total = Quality.scaleCount(line.Count or 1, params.CountScale * (options.Scale or 1))\n"
         "\t\t\tProjectileRenderer:PlayInkGlobs(origin, direction, color, total, scale, line.Speed, line.Spread)\n",
         "\t\t\tlocal total = Quality.scaleCount(line.Count or 1, params.CountScale * (options.Scale or 1) * (options.Count or 1))\n"
         "\t\t\tProjectileRenderer:PlayInkGlobs(origin, direction, color, total, scale, line.Speed, line.Spread, line.Land)\n",
         "globs land"),
        ("\t\t\t\tif line.Ground then\n", "\t\t\t\tif line.Ground and not options.Surface then\n", "ground", 2),
        ("local function onVisualFormChanged(id: number, form: string)\n",
         part("fx_helpers.lua") + "local function onVisualFormChanged(id: number, form: string)\n",
         "helpers"),
        (OLD_HANDLERS_VISUAL, NEW_HANDLERS_VISUAL, "visual form"),
        (OLD_LOCAL, NEW_LOCAL, "local handlers"),
        (OLD_SWIM, NEW_SWIM, "local wake"),
        (OLD_REMOTE, NEW_REMOTE, "remote wake"),
        ("\t\tWakes = played.SwimWake or 0,\n",
         "\t\tWakes = (played.SwimWake or 0) + (played.WallWake or 0),\n",
         "stats"),
    ],
}

results = {}
for name, edits in CHANGES.items():
    text = load(name)
    for edit in edits:
        anchor, replacement, label = edit[0], edit[1], edit[2]
        times = edit[3] if len(edit) > 3 else 1
        text = patch(text, anchor, replacement, name + ": " + label, times)
    results[name] = text

os.makedirs(OUT, exist_ok=True)
for name, text in results.items():
    with open(os.path.join(OUT, name), "w") as f:
        f.write(text)
    print("wrote", name)
