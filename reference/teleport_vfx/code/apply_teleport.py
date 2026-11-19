# Re-applies the teleport (Super Jump) ink VFX of 2026-10-09 to fresh sources.
#   python3 -I apply_teleport.py <src dir> <out dir>
# <src dir> holds the Studio sources (ShotVfxConfig.lua, ShotVfx.lua, ProjectileRenderer.lua, JumpMarkers.lua,
# MapController.lua, FXConfig.lua) as pulled; patched copies are written to <out dir>. Every anchor must match exactly
# once, otherwise nothing is written and the failing anchor is printed.
import os
import sys

SRC = sys.argv[1]
OUT = sys.argv[2]
HERE = os.path.dirname(os.path.abspath(__file__))
PARTS = os.path.join(HERE, "parts")


def part(name):
    with open(os.path.join(PARTS, name)) as f:
        return f.read()


def patch(text, anchor, replacement, label):
    count = text.count(anchor)
    if count != 1:
        raise SystemExit("%s: anchor found %d times:\n%s" % (label, count, anchor[:200]))
    return text.replace(anchor, replacement)


def load(name):
    with open(os.path.join(SRC, name)) as f:
        return f.read()


results = {}

# ---------------------------------------------------------------- ShotVfxConfig
cfg = load("ShotVfxConfig.lua")
cfg = patch(
    cfg,
    "\tOwner: shot VFX (reference/shot_vfx/CHANGES.md).\n]]",
    "\t(teleport, 2026-10-09) Super Jump ink: the jumper's flight trail and goo, the public landing marker, the launch\n"
    "\tand the landing splash (SuperJump, Fields, DripStyles, the TrailDrops / SwirlFlat / RiseDrops / RiseSpecs emitters;\n"
    "\treference/teleport_vfx/CHANGES.md).\n"
    "\tOwner: shot VFX (reference/shot_vfx/CHANGES.md).\n]]",
    "cfg header",
)
cfg = patch(
    cfg,
    "\t} :: { [string]: EmitterSpec },\n",
    part("cfg_emitters.lua") + "\t} :: { [string]: EmitterSpec },\n",
    "cfg emitters",
)
cfg = patch(
    cfg,
    '\t\tMuzzle = { "MuzzleSplat", "MuzzleDrops" },\n\t},\n',
    '\t\tMuzzle = { "MuzzleSplat", "MuzzleDrops" },\n'
    "\t\t-- (teleport) the teardrops hanging along a Super Jump's arc, and the swirl ring lying flat (launch, landing,\n"
    "\t\t-- the landing marker's ripples)\n"
    '\t\tJumpTrail = { "TrailDrops" },\n'
    '\t\tJumpRipple = { "SwirlFlat" },\n'
    "\t},\n",
    "cfg sets",
)
cfg = patch(
    cfg,
    "\t\tCanister = { Width = 1.3, Lifetime = 0.26 },\n\t},\n",
    "\t\tCanister = { Width = 1.3, Lifetime = 0.26 },\n"
    "\t\t-- (teleport) a Super Jump seen by everyone else: the round's trail, squid-wide, a long streak across the sky\n"
    "\t\tSuperJump = { Width = 2.2, Lifetime = 0.42 },\n"
    "\t\t-- the jumper's own: the camera rides right behind them, so a thin, short one (no ink smeared over the view)\n"
    "\t\tSuperJumpSelf = { Width = 0.7, Lifetime = 0.1 },\n"
    "\t},\n",
    "cfg trails",
)
cfg = patch(
    cfg,
    "\t-- Quality tiers (FXController's GraphicsQuality rules, FXController/Quality).\n",
    part("cfg_superjump.lua") + "\t-- Quality tiers (FXController's GraphicsQuality rules, FXController/Quality).\n",
    "cfg superjump",
)
results["ShotVfxConfig.lua"] = cfg

# ---------------------------------------------------------------- ShotVfx
vfx = load("ShotVfx.lua")
for anchor, replacement, label in [
    (
        "\tCarried: number, -- ink trails following grenades / rockets / canisters\n",
        "\tCarried: number, -- ink trails following grenades / rockets / canisters / super jumps\n"
        "\tFields: number, -- (teleport) areas of rising ink showing (Super Jump landing markers)\n",
        "vfx stats type",
    ),
    (
        "type BeamFx = {\n",
        part("vfx_field_type.lua") + "type BeamFx = {\n",
        "vfx field type",
    ),
    (
        "\tDrip: (self: ShotVfx, position: Vector3, velocity: Vector3, color: Color3, width: number) -> boolean,\n",
        "\tDrip: (self: ShotVfx, position: Vector3, velocity: Vector3, color: Color3, width: number, style: string?) -> boolean,\n",
        "vfx drip type",
    ),
    (
        "\tRing: (self: ShotVfx, center: Vector3, radius: number, color: Color3) -> boolean,\n",
        "\tRing: (self: ShotVfx, center: Vector3, radius: number, color: Color3) -> boolean,\n"
        "\tPlaySet: (self: ShotVfx, position: Vector3, direction: Vector3, color: Color3, set: string, scale: number?, range: number?) -> boolean,\n"
        "\tField: (self: ShotVfx, key: string, position: Vector3, radius: number, color: Color3, preset: string) -> (),\n",
        "vfx methods type",
    ),
    (
        "local RING = CFG.Ring\n",
        "local RING = CFG.Ring\nlocal DRIP_STYLES = CFG.DripStyles :: { [string]: any }\nlocal FIELDS = CFG.Fields :: { [string]: any }\n",
        "vfx locals",
    ),
    (
        "function Methods.Drip(self: Self, position: Vector3, velocity: Vector3, color: Color3, width: number): boolean\n",
        "-- `style` (ShotVfxConfig.DripStyles) changes the drip's size, fall and life (nil = a round's drip).\n"
        "function Methods.Drip(self: Self, position: Vector3, velocity: Vector3, color: Color3, width: number, style: string?): boolean\n",
        "vfx drip sig",
    ),
    (
        "\tif self._drips >= DRIP.MaxLive then\n\t\tmakeRoom(self, false)\n\tend\n\tlocal rng = self._rng\n\tlocal bit = takeBit(self, color, false)\n"
        "\tlocal size = pick(rng, DRIP.Size) * math.max(width, 0.2)\n"
        "\tbit.Size = Vector3.new(size, size, size * DRIP.Stretch)\n"
        "\tbit.Position = position\n"
        "\tbit.Velocity = velocity * DRIP.Carry\n"
        "\t\t+ Vector3.new((rng:NextNumber() * 2 - 1) * DRIP.Jitter, -pick(rng, DRIP.Drop), (rng:NextNumber() * 2 - 1) * DRIP.Jitter)\n"
        "\tbit.Life = pick(rng, DRIP.Life)\n"
        "\tbit.Gravity = DRIP.Gravity\n"
        "\tbit.Shrink = DRIP.Shrink\n",
        "\tif self._drips >= DRIP.MaxLive then\n\t\tmakeRoom(self, false)\n\tend\n"
        "\tlocal look = (if style ~= nil then DRIP_STYLES[style] else nil) or DRIP\n"
        "\tlocal rng = self._rng\n\tlocal bit = takeBit(self, color, false)\n"
        "\tlocal size = pick(rng, look.Size) * math.max(width, 0.2)\n"
        "\tbit.Size = Vector3.new(size, size, size * look.Stretch)\n"
        "\tbit.Position = position\n"
        "\tbit.Velocity = velocity * look.Carry\n"
        "\t\t+ Vector3.new((rng:NextNumber() * 2 - 1) * look.Jitter, -pick(rng, look.Drop), (rng:NextNumber() * 2 - 1) * look.Jitter)\n"
        "\tbit.Life = pick(rng, look.Life)\n"
        "\tbit.Gravity = look.Gravity\n"
        "\tbit.Shrink = look.Shrink\n",
        "vfx drip body",
    ),
    (
        "\t_clock: number, -- seconds of Step time (orb specks)\n}\n",
        "\t_clock: number, -- seconds of Step time (orb specks)\n"
        "\t_fields: { [string]: Field }, -- (teleport) areas of rising ink showing\n"
        "\t_fading: { Field }, -- ... stopped, fading out\n"
        "\t_fieldPool: { Field },\n}\n",
        "vfx self type",
    ),
    (
        "\t\t_orbPool = {},\n\t\t_clock = 0,\n\t}\n",
        "\t\t_orbPool = {},\n\t\t_clock = 0,\n\t\t_fields = {},\n\t\t_fading = {},\n\t\t_fieldPool = {},\n\t}\n",
        "vfx constructor",
    ),
    (
        "\t\t\tfor _, emitter in slot.Emitters do\n\t\t\t\temitter.TimeScale = self._timeScale\n\t\t\tend\n\t\tend\n\tend\nend\n",
        "\t\t\tfor _, emitter in slot.Emitters do\n\t\t\t\temitter.TimeScale = self._timeScale\n\t\t\tend\n\t\tend\n\tend\n"
        "\tfor _, list in { self._fields, self._fading, self._fieldPool } :: { any } do\n"
        "\t\tfor _, field in list do\n\t\t\tfor _, emitter in (field :: Field).Emitters do\n\t\t\t\temitter.TimeScale = self._timeScale\n\t\t\tend\n\t\tend\n\tend\nend\n",
        "vfx timescale fields",
    ),
    (
        "\t    them, the round trail's look) and drop drips; the Tidal Slam throws a ring of globs (Ring).\n",
        "\t    them, the round trail's look) and drop drips; the Tidal Slam throws a ring of globs (Ring).\n"
        "\t(teleport, 2026-10-09) the Super Jump (MapController's JumpMarkers drives it through ProjectileRenderer):\n"
        "\t  * PlaySet: any ShotVfxConfig.Sets set at a spot (the teardrops along the jump's arc, the flat swirl ripple);\n"
        "\t  * Field: an area of rising ink refreshed every frame (the landing marker: an ink column of beams with\n"
        "\t    teardrops and specks climbing it from a ring; rate emitters on a pooled part that never moves fast);\n"
        "\t  * Drip styles (ShotVfxConfig.DripStyles): the jumper's goo.\n",
        "vfx header text",
    ),
    (
        "\t\tvfx:Drip(position, velocity, color, width) -> boolean\n",
        "\t\tvfx:Drip(position, velocity, color, width, style?) -> boolean\n",
        "vfx header drip",
    ),
    (
        "\t\tvfx:Ring(center, radius, color) -> boolean\n",
        "\t\tvfx:Ring(center, radius, color) -> boolean\n"
        "\t\tvfx:PlaySet(position, direction, color, set, scale?, range?) -> boolean\n"
        "\t\tvfx:Field(key, position, radius, color, preset)  -- every frame while it should show (Fields presets)\n",
        "vfx header api",
    ),
    (
        "------------------------------------------------------------------------------------------------\n-- Frame step\n",
        part("vfx_methods.lua") + "------------------------------------------------------------------------------------------------\n-- Frame step\n",
        "vfx new methods",
    ),
    (
        "\t-- orbs not refreshed last frame go\n",
        part("vfx_step_fields.lua") + "\t-- orbs not refreshed last frame go\n",
        "vfx step fields",
    ),
    (
        "\tfor key, orb in self._orbs do\n\t\tself._orbs[key] = nil\n\t\torb.Part.CFrame = HIDDEN\n\t\ttable.insert(self._orbPool, orb)\n\tend\n\tfor _, entry in self._retiring do\n",
        "\tfor key, orb in self._orbs do\n\t\tself._orbs[key] = nil\n\t\torb.Part.CFrame = HIDDEN\n\t\ttable.insert(self._orbPool, orb)\n\tend\n"
        "\tfor key, field in self._fields do\n\t\tself._fields[key] = nil\n\t\tstopField(field)\n\t\tfor _, emitter in field.Emitters do\n\t\t\temitter:Clear()\n\t\tend\n\t\tpoolField(self, field)\n\tend\n"
        "\tfor index = #self._fading, 1, -1 do\n\t\tlocal field = self._fading[index]\n\t\tself._fading[index] = nil\n\t\tfor _, emitter in field.Emitters do\n\t\t\temitter:Clear()\n\t\tend\n\t\tpoolField(self, field)\n\tend\n"
        "\tfor _, entry in self._retiring do\n",
        "vfx clear fields",
    ),
    (
        "\t\tOrbs = (function(): number\n\t\t\tlocal n = 0\n\t\t\tfor _ in self._orbs do\n\t\t\t\tn += 1\n\t\t\tend\n\t\t\treturn n\n\t\tend)(),\n",
        "\t\tOrbs = (function(): number\n\t\t\tlocal n = 0\n\t\t\tfor _ in self._orbs do\n\t\t\t\tn += 1\n\t\t\tend\n\t\t\treturn n\n\t\tend)(),\n"
        "\t\tFields = (function(): number\n\t\t\tlocal n = 0\n\t\t\tfor _ in self._fields do\n\t\t\t\tn += 1\n\t\t\tend\n\t\t\treturn n\n\t\tend)(),\n",
        "vfx stats fields",
    ),
    (
        "\tfor _, orb in self._orbPool do\n\t\torb.Part:Destroy()\n\tend\n\ttable.clear(self._orbPool)\n",
        "\tfor _, orb in self._orbPool do\n\t\torb.Part:Destroy()\n\tend\n\ttable.clear(self._orbPool)\n"
        "\tfor _, field in self._fieldPool do\n\t\tfield.Part:Destroy()\n\tend\n\ttable.clear(self._fieldPool)\n",
        "vfx destroy fields",
    ),
]:
    vfx = patch(vfx, anchor, replacement, label)
results["ShotVfx.lua"] = vfx

# ---------------------------------------------------------------- ProjectileRenderer
pr = load("ProjectileRenderer.lua")
pr = patch(
    pr,
    "-- An ink-mesh drip falling off something flying at `position` with `velocity`.\n"
    "function ProjectileRenderer:DripInk(position: Vector3, velocity: Vector3, color: Color3, width: number?)\n"
    "\tif typeof(position) ~= \"Vector3\" or typeof(velocity) ~= \"Vector3\" or typeof(color) ~= \"Color3\" then\n"
    "\t\terror(\"ProjectileRenderer:DripInk: expected (Vector3, Vector3, Color3, number?)\", 2)\n"
    "\tend\n"
    "\tgetVfx():Drip(position, velocity, color, if type(width) == \"number\" then width else ShotVfxConfig.ThrownDrip.Width)\n"
    "end\n",
    "-- An ink-mesh drip falling off something flying at `position` with `velocity` (style = ShotVfxConfig.DripStyles).\n"
    "function ProjectileRenderer:DripInk(position: Vector3, velocity: Vector3, color: Color3, width: number?, style: string?)\n"
    "\tif typeof(position) ~= \"Vector3\" or typeof(velocity) ~= \"Vector3\" or typeof(color) ~= \"Color3\" then\n"
    "\t\terror(\"ProjectileRenderer:DripInk: expected (Vector3, Vector3, Color3, number?, string?)\", 2)\n"
    "\tend\n"
    "\tgetVfx():Drip(\n"
    "\t\tposition,\n"
    "\t\tvelocity,\n"
    "\t\tcolor,\n"
    "\t\tif type(width) == \"number\" then width else ShotVfxConfig.ThrownDrip.Width,\n"
    "\t\tif type(style) == \"string\" then style else nil\n"
    "\t)\n"
    "end\n",
    "pr dripink",
)
pr = patch(
    pr,
    "function ProjectileRenderer:GetStats(): Stats\n",
    part("pr_api.lua") + "function ProjectileRenderer:GetStats(): Stats\n",
    "pr api",
)
pr = patch(
    pr,
    "\tgrenade or canister), :DripInk(position, velocity, color, width?), :PlayInkRing(center, radius, color),\n"
    "\t:PlayMuzzle(origin, direction, color, rounds?, scale?).\n]]",
    "\tgrenade or canister), :DripInk(position, velocity, color, width?, style?), :PlayInkRing(center, radius, color),\n"
    "\t:PlayMuzzle(origin, direction, color, rounds?, scale?). (teleport, 2026-10-09, MapController's Super Jump)\n"
    "\t:PlayInkSet(position, direction, color, set, scale?, range?) and :FieldInk(key, position, radius, color, preset).\n]]",
    "pr header",
)
results["ProjectileRenderer.lua"] = pr

# ---------------------------------------------------------------- JumpMarkers (whole new body)
jm = load("JumpMarkers.lua")
if "export type Effects" in jm:
    raise SystemExit("JumpMarkers: already patched")
if "function JumpMarkers.new(resolveFeet: ((combatantId: number) -> Vector3?)?): JumpMarkers" not in jm:
    raise SystemExit("JumpMarkers: unexpected source (re-merge parts/JumpMarkers.lua by hand)")
results["JumpMarkers.lua"] = part("JumpMarkers.lua")

# ---------------------------------------------------------------- MapController
mc = load("MapController.lua")
mc = patch(
    mc,
    "\t\t\"CameraController\",\n\t\t\"AudioController\",\n\t},\n",
    "\t\t\"CameraController\",\n\t\t\"AudioController\",\n\t\t\"ProjectileRenderer\", -- (teleport, 2026-10-09) the Super Jump's ink VFX\n\t},\n",
    "mc deps",
)
mc = patch(
    mc,
    "local UIController = require(script.Parent.UIController)\n",
    "local UIController = require(script.Parent.UIController)\n"
    "local ProjectileRenderer = require(script.Parent.Parent.Rendering.ProjectileRenderer)\n",
    "mc require",
)
mc = patch(
    mc,
    "\tmarkers = JumpMarkers.new(feetOf) -- (Chat 28) charge markers follow the teammate\n",
    part("mc_effects.lua"),
    "mc markers",
)
mc = patch(
    mc,
    "\t  * SuperJumpEvent (every client): JumpMarkers draws the public landing warning and pulses; for the\n",
    "\t  * SuperJumpEvent (every client): JumpMarkers draws the public landing warning and pulses ((teleport,\n"
    "\t    2026-10-09) and the jump's ink through ProjectileRenderer: flight trail and goo, launch and landing\n"
    "\t    splashes, the marker's ink column); for the\n",
    "mc header",
)
results["MapController.lua"] = mc

# ---------------------------------------------------------------- FXConfig
fx = load("FXConfig.lua")
fx = patch(
    fx,
    "\t\t-- Super Jump launch / landing (Chat 13): data { Position, Color }.\n"
    "\t\tSuperJumpLaunch = {\n"
    "\t\t\tCritical = true,\n"
    "\t\t\tSound = \"SuperJump\",\n"
    "\t\t\tLines = {\n"
    "\t\t\t\t{ Style = \"Droplet\", Count = 16, Speed = { 18, 30 }, Spread = 22, Direction = \"Up\" },\n"
    "\t\t\t\t{ Style = \"RingLarge\", Count = 1, Speed = { 0.02, 0.02 }, Spread = 0, Direction = \"Up\", Ground = true },\n"
    "\t\t\t\t{ Style = \"Mist\", Count = 2, Speed = { 2, 4 }, Spread = 60, Direction = \"Up\", MinQuality = 2 },\n"
    "\t\t\t},\n"
    "\t\t},\n"
    "\t\tSuperJumpLand = {\n"
    "\t\t\tCritical = true,\n"
    "\t\t\tSound = \"SuperJumpLand\",\n"
    "\t\t\tShake = 0.35,\n"
    "\t\t\tLines = {\n"
    "\t\t\t\t{ Style = \"SplashLarge\", Count = 1, Speed = { 0.5, 1 }, Spread = 0, Direction = \"Up\" },\n"
    "\t\t\t\t{ Style = \"Droplet\", Count = 16, Speed = { 12, 24 }, Spread = 80, Direction = \"Up\" },\n"
    "\t\t\t\t{ Style = \"RingLarge\", Count = 1, Speed = { 0.02, 0.02 }, Spread = 0, Direction = \"Up\", Ground = true },\n"
    "\t\t\t},\n"
    "\t\t},\n",
    "\t\t-- Super Jump launch / landing (Chat 13): data { Position, Color }. (teleport, 2026-10-09) the ink itself (the\n"
    "\t\t-- pack's splash, swirl ripple and ink globs, the flight trail, the landing marker) is drawn by MapController's\n"
    "\t\t-- JumpMarkers through ProjectileRenderer's ink VFX; these keep the sounds, the shake and a soft puff.\n"
    "\t\tSuperJumpLaunch = {\n"
    "\t\t\tCritical = true,\n"
    "\t\t\tSound = \"SuperJump\",\n"
    "\t\t\tLines = {\n"
    "\t\t\t\t{ Style = \"Mist\", Count = 2, Speed = { 2, 4 }, Spread = 60, Direction = \"Up\", MinQuality = 2 },\n"
    "\t\t\t},\n"
    "\t\t},\n"
    "\t\tSuperJumpLand = {\n"
    "\t\t\tCritical = true,\n"
    "\t\t\tSound = \"SuperJumpLand\",\n"
    "\t\t\tShake = 0.35,\n"
    "\t\t\tLines = {\n"
    "\t\t\t\t{ Style = \"Mist\", Count = 3, Speed = { 2, 6 }, Spread = 80, Direction = \"Up\", MinQuality = 2 },\n"
    "\t\t\t},\n"
    "\t\t},\n",
    "fx recipes",
)
results["FXConfig.lua"] = fx

os.makedirs(OUT, exist_ok=True)
for name, text in results.items():
    with open(os.path.join(OUT, name), "w") as f:
        f.write(text)
    print("wrote", name)
