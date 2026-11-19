# Re-applies the gun muzzle shot (2026-10-11, reference/muzzle_vfx/CHANGES.md) to freshly pulled Studio sources.
#   python3 -I apply_muzzle.py <pulled sources dir> <out dir>
# Files: ShotVfxConfig.lua, ShotVfx.lua, ProjectileRenderer.lua, FXController.lua (+ the spec, ShotVfxSpec.lua).
# Every anchor must match EXACTLY ONCE, or nothing is written and the failing anchor is printed. Larger insertions
# live in ./parts.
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
        raise SystemExit("%s: anchor found %d times:\n%s" % (label, count, anchor[:300]))
    return text.replace(anchor, replacement)


def after(anchor, addition):
    return (anchor, anchor + addition)


def before(anchor, addition):
    return (anchor, addition + anchor)


CFG_HEADER = """\t(muzzle shot, 2026-10-11) every gun's shot plays a small muzzle shot on the shooter's visible barrel, made of the
\tsame pieces: the splat flipbook as a quick flash, the teardrops as spikes, the swirl ring, a streak in the trail's look,
\tink-mesh globs and drips (MuzzleShot, the MuzzleFlash / MuzzleSpikes / MuzzleRing emitters, Sets.MuzzleShot,
\tDripStyles.Muzzle, each tier's MuzzleShot; reference/muzzle_vfx/CHANGES.md).
"""

TIER_TYPE = """\t-- (muzzle shot) what a gun's muzzle shot draws besides its flash: the spikes, the ring, the streak, and each shot's
\t-- chance of a drip off the barrel
\tMuzzleShot: { Spikes: boolean, Ring: boolean, Streak: boolean, Dribble: number },
"""

VFX_HEADER = """\t(muzzle shot, 2026-10-11) MuzzleShot: a gun's shot leaves its VISIBLE barrel (an Attachment: the puppet's Muzzle) with
\ta small muzzle shot that rides the gun: a pooled rig follows the barrel (BulkMoveTo with the rest) and carries the
\tflash, spikes and ring (Sets.MuzzleShot, LockedToPart) and a short streak in the trail's look from the tip to the
\tshot's path; ink-mesh globs and now and then a drip (DripStyles.Muzzle) fall off it in the world. A known gun's
\tmeasured tip and barrel way (MuzzleShot.Tips / GunYaw; pure helper barrelTip) stand in for its off-tip Grip.Muzzle.
"""

VFX_STATS = """\tMuzzleShots: number, -- (muzzle shot) muzzle shots played on a gun's barrel
\tMuzzles: number, -- ... splashes played where the rounds leave (no barrel: the showroom, Super Jump launches)
\tMuzzleRigs: number, -- rigs following a barrel now
"""

VFX_TYPE = """-- (muzzle shot) A rig riding a gun's barrel while its muzzle shot shows: a pooled invisible part (+Y = the ink's way
-- out) with the flash, spikes and ring (LockedToPart: they move with the gun) and the streak (a Beam from the tip).
type MuzzleRig = {
\tPart: BasePart,
\tFlash: Attachment, -- the emitters (FlashAhead along +Y)
\tTip: Attachment, -- the streak's ends
\tEnd: Attachment,
\tStreak: Beam,
\tEmitters: { [string]: ParticleEmitter },
\tLook: string, -- "colour@scale" its emitters are built for ("" = none yet)
\tBarrel: Attachment?,
\tBase: BasePart?, -- the part it rides (the barrel's: the gun's Grip)
\tLocal: CFrame, -- its frame in Base's space (at the tip, +Y = the ink's way out)
\tScale: number,
\tAge: number, -- seconds since its last shot
\tStreakAge: number,
\tStreakWidth: number,
\tDribbleAt: number, -- Step clock before which it drips no more
\tUsed: number, -- self._uses at its last shot (the least recently fired one goes first)
}

"""

CHANGES = {
    "ShotVfxConfig.lua": [
        before("\tOwner: shot VFX (reference/shot_vfx/CHANGES.md).\n", CFG_HEADER),
        after("\tGoo: { StrandScale: number, BeadScale: number, Trails: boolean, Drips: boolean, MaxLive: number, MaxBursts: number },\n", TIER_TYPE),
        before("\t\t-- (teleport, 2026-10-09) teardrops (the pack's \"ShardDrop\", like PuddleDrops) hanging along a Super Jump's\n", part("cfg_emitters.lua")),
        after("\t\tMuzzle = { \"MuzzleSplat\", \"MuzzleDrops\" },\n",
              "\t\t-- (muzzle shot, 2026-10-11) a gun's muzzle shot on its barrel: the flash, its spikes, the ring (+ the streak, globs\n"
              "\t\t-- and drips: ShotVfx:MuzzleShot)\n"
              "\t\tMuzzleShot = { \"MuzzleFlash\", \"MuzzleSpikes\", \"MuzzleRing\" },\n"),
        after("\t\tRocket = 0.62,\n\t},\n", part("cfg_block.lua")),
        after("\t\t\tLife = { 0.6, 0.95 },\n\t\t\tShrink = 0.35,\n\t\t},\n", part("cfg_drip.lua")),
        after("MaxLive = 60, MaxBursts = 2 },\n", "\t\t\tMuzzleShot = { Spikes = true, Ring = false, Streak = true, Dribble = 0 },\n"),
        after("MaxLive = 140, MaxBursts = 3 },\n", "\t\t\tMuzzleShot = { Spikes = true, Ring = true, Streak = true, Dribble = 0.2 },\n"),
        after("MaxLive = 260, MaxBursts = 3 },\n", "\t\t\tMuzzleShot = { Spikes = true, Ring = true, Streak = true, Dribble = 0.3 },\n"),
    ],
    "ShotVfx.lua": [
        before("\tOwner: shot VFX.\n]]", VFX_HEADER),
        after("\t\tvfx:Muzzle(position, direction, color, rounds?, scale?) -> boolean\n",
              "\t\tvfx:MuzzleShot(barrel, origin, direction, color, rounds?, big?) -> boolean   -- (muzzle shot)\n"),
        after("\tGooThinned: number, -- ... of them drawn thin (far away, or MaxBursts already showing)\n", VFX_STATS),
        before("export type ShotVfx = {\n", VFX_TYPE),
        after("\tMuzzle: (self: ShotVfx, position: Vector3, direction: Vector3, color: Color3, rounds: number?, scale: number?) -> boolean,\n",
              "\tMuzzleShot: (self: ShotVfx, barrel: Attachment, origin: Vector3, direction: Vector3, color: Color3, rounds: number?, big: boolean?) -> boolean,\n"),
        after("local MUZZLE = CFG.Muzzle\n",
              "local MUZZLE_SHOT = CFG.MuzzleShot\n"
              "local YAWED_BARREL = CFrame.Angles(0, MUZZLE_SHOT.GunYaw, 0).LookVector -- (muzzle shot) a known gun's barrel, grip space\n"),
        after("\t\tGooThinned: number,\n", "\t\tMuzzleShots: number,\n\t\tMuzzles: number,\n"),
        after("\t_bitSerial: number,\n",
              "\t_rigs: { [Attachment]: MuzzleRig }, -- (muzzle shot) live rigs by the barrel they follow\n"
              "\t_rigCount: number,\n"
              "\t_rigPool: { MuzzleRig },\n"),
        after("\t\t\tGooThinned = 0,\n", "\t\t\tMuzzleShots = 0,\n\t\t\tMuzzles = 0,\n"),
        after("\t\t_bitSerial = 0,\n", "\t\t_rigs = {},\n\t\t_rigCount = 0,\n\t\t_rigPool = {},\n"),
        ("\t\tfor _ = 1, globs do\n\t\t\tspawnBlob(self, position, axis, color, 1, nil, look)\n\t\tend\n\tend\n\treturn true\nend\n",
         "\t\tfor _ = 1, globs do\n\t\t\tspawnBlob(self, position, axis, color, 1, nil, look)\n\t\tend\n\tend\n\tself._stats.Muzzles += 1\n\treturn true\nend\n\n"
         + part("vfx_method.lua").rstrip("\n") + "\n"),
        before("\tself._impactsThisFrame = 0\n\tself._muzzlesThisFrame = 0\nend\n",
               "\tstepRigs(self, step, parts, cframes) -- (muzzle shot)\n"),
        ("\t\t\t\t\tapplyLook(self, emitter, spec, bank.Scale)\n\t\t\t\tend\n\t\t\tend\n\t\tend\n\tend\nend\n",
         "\t\t\t\t\tapplyLook(self, emitter, spec, bank.Scale)\n\t\t\t\tend\n\t\t\tend\n\t\tend\n\tend\n"
         "\tfor _, list in { self._rigs, self._rigPool } :: { any } do\n"
         "\t\tfor _, rig in list do\n"
         "\t\t\tfor name, emitter in (rig :: MuzzleRig).Emitters do\n"
         "\t\t\t\tlocal spec = EMITTERS[name]\n"
         "\t\t\t\tif spec ~= nil and spec.Texture == texture then\n"
         "\t\t\t\t\tapplyLook(self, emitter, spec, (rig :: MuzzleRig).Scale)\n"
         "\t\t\t\tend\n"
         "\t\t\tend\n"
         "\t\tend\n"
         "\tend\n"
         "end\n"),
        ("\t\t\tfor _, emitter in (field :: Field).Emitters do\n\t\t\t\temitter.TimeScale = self._timeScale\n\t\t\tend\n\t\tend\n\tend\nend\n",
         "\t\t\tfor _, emitter in (field :: Field).Emitters do\n\t\t\t\temitter.TimeScale = self._timeScale\n\t\t\tend\n\t\tend\n\tend\n"
         "\tfor _, list in { self._rigs, self._rigPool } :: { any } do\n"
         "\t\tfor _, rig in list do\n"
         "\t\t\tfor _, emitter in (rig :: MuzzleRig).Emitters do\n"
         "\t\t\t\temitter.TimeScale = self._timeScale\n"
         "\t\t\tend\n"
         "\t\tend\n"
         "\tend\n"
         "end\n"),
        ("\t\t\tfor _, emitter in slot.Emitters do\n\t\t\t\temitter:Clear()\n\t\t\tend\n\t\tend\n\tend\nend\n\nfunction Methods.GetStats",
         "\t\t\tfor _, emitter in slot.Emitters do\n\t\t\t\temitter:Clear()\n\t\t\tend\n\t\tend\n\tend\n"
         "\tfor barrel, rig in self._rigs do\n"
         "\t\tself._rigs[barrel] = nil\n"
         "\t\tfor _, emitter in rig.Emitters do\n"
         "\t\t\temitter:Clear()\n"
         "\t\tend\n"
         "\t\tpoolRig(self, rig)\n"
         "\tend\n"
         "\tself._rigCount = 0\n"
         "end\n\nfunction Methods.GetStats"),
        after("\t\tGooThinned = self._stats.GooThinned,\n",
              "\t\tMuzzleShots = self._stats.MuzzleShots,\n\t\tMuzzles = self._stats.Muzzles,\n\t\tMuzzleRigs = self._rigCount,\n"),
        after("\ttable.clear(self._fieldPool)\n",
              "\tfor _, rig in self._rigPool do\n\t\trig.Part:Destroy()\n\tend\n\ttable.clear(self._rigPool)\n"),
    ],
    "ProjectileRenderer.lua": [
        ("\tNearFade: the trail's near end never fills the screen. Third-person cameras are farther away, so nothing changes there.\n]]",
         "\tNearFade: the trail's near end never fills the screen. Third-person cameras are farther away, so nothing changes there.\n"
         "\t(muzzle shot, 2026-10-11, reference/muzzle_vfx) :HintMuzzle(origin, barrel) (FXController, for every local and\n"
         "\tremote gun shot): the frame's shot leaving `origin` comes out of `barrel`, the shooter's visible gun tip, so its\n"
         "\tmuzzle effect is ShotVfx's muzzle shot riding that barrel; shots without a hint keep the splash where they leave.\n]]"),
        after("local MUZZLE = ShotVfxConfig.Muzzle\n", "local MUZZLE_SHOT = ShotVfxConfig.MuzzleShot\n"),
        after("\tFireballs: number, -- Ink RPG: PlayExplosion calls\n",
              "\tMuzzleMisses: number, -- (muzzle shot) gun shots with no barrel: their splash played where they left\n"),
        ("local counters = { Spawned = 0, Impacts = 0, Bursts = 0, Beams = 0 }\n",
         "local counters = { Spawned = 0, Impacts = 0, Bursts = 0, Beams = 0, MuzzleMisses = 0 }\n"),
        ("\t\tif entry.Color == color and (entry.Origin - origin).Magnitude <= MUZZLE.Group then\n",
         "\t\tif entry.Color == color and (entry.Origin - origin).Magnitude <= MUZZLE.Group and (entry.External == true) == (external == true) then\n"),
        after("\t\tFireballs = fireballs,\n", "\t\tMuzzleMisses = counters.MuzzleMisses,\n"),
        ("type MuzzleShot = { Origin: Vector3, Direction: Vector3, Color: Color3, Rounds: number, Scale: number? }\nlocal muzzleQueue: { MuzzleShot } = {}\n",
         "type MuzzleShot = { Origin: Vector3, Direction: Vector3, Color: Color3, Rounds: number, Scale: number?, External: boolean? }\n"
         "local muzzleQueue: { MuzzleShot } = {}\n"
         "-- (muzzle shot, 2026-10-11) this frame's barrels: the shot leaving Origin comes out of Barrel (FXController's hints)\n"
         "type BarrelHint = { Origin: Vector3, Barrel: Attachment }\n"
         "local barrelHints: { BarrelHint } = {}\n"
         "local MAX_BARREL_HINTS = 64 -- a frame's hints (a renderer that never steps keeps no more)\n"),
        ("local function queueMuzzle(origin: Vector3, direction: Vector3, color: Color3, scale: number?)\n",
         "local function queueMuzzle(origin: Vector3, direction: Vector3, color: Color3, scale: number?, external: boolean?)\n"),
        ("\ttable.insert(muzzleQueue, { Origin = origin, Direction = unit, Color = color, Rounds = 1, Scale = scale })\nend\n",
         "\ttable.insert(muzzleQueue, { Origin = origin, Direction = unit, Color = color, Rounds = 1, Scale = scale, External = external })\nend\n\n"
         "-- (muzzle shot) the hinted barrel of the frame's shot leaving `origin` (the nearest hint within HintRadius)\n"
         "local function barrelFor(origin: Vector3): Attachment?\n"
         "\tlocal best: Attachment? = nil\n"
         "\tlocal bestGap = MUZZLE_SHOT.HintRadius\n"
         "\tfor _, hint in barrelHints do\n"
         "\t\tlocal gap = (hint.Origin - origin).Magnitude\n"
         "\t\tif gap <= bestGap and hint.Barrel.Parent ~= nil then\n"
         "\t\t\tbest = hint.Barrel\n"
         "\t\t\tbestGap = gap\n"
         "\t\tend\n"
         "\tend\n"
         "\treturn best\n"
         "end\n"),
        ("\ttable.clear(muzzleQueue)\n\tfor key, laser in lasers do\n",
         "\ttable.clear(muzzleQueue)\n\ttable.clear(barrelHints)\n\tfor key, laser in lasers do\n"),
        ("\t\tqueueMuzzle(origin, direction, color, scale)\n\tend\nend\n",
         "\t\tqueueMuzzle(origin, direction, color, scale, true)\n\tend\nend\n\n"
         "-- (muzzle shot, 2026-10-11) The shot leaving `origin` this frame comes out of `barrel` (FXController: the shooter's\n"
         "-- puppet's Muzzle attachment, the visible gun tip): its muzzle effect is the muzzle shot riding that barrel. Call it\n"
         "-- in the frame its rounds spawn.\n"
         "function ProjectileRenderer:HintMuzzle(origin: Vector3, barrel: Attachment)\n"
         "\tif typeof(origin) ~= \"Vector3\" or typeof(barrel) ~= \"Instance\" or not barrel:IsA(\"Attachment\") then\n"
         "\t\terror(\"ProjectileRenderer:HintMuzzle: expected (Vector3, Attachment)\", 2)\n"
         "\tend\n"
         "\tif #barrelHints < MAX_BARREL_HINTS then\n"
         "\t\ttable.insert(barrelHints, { Origin = origin, Barrel = barrel })\n"
         "\tend\n"
         "end\n"),
        ("\t\tfor _, shot in muzzleQueue do\n\t\t\teffects:Muzzle(shot.Origin, shot.Direction, shot.Color, shot.Rounds, shot.Scale)\n\t\tend\n\t\ttable.clear(muzzleQueue)\n",
         "\t\tfor _, shot in muzzleQueue do\n"
         "\t\t\t-- (muzzle shot) a hinted shot's muzzle shot rides the shooter's barrel; the rest splash where they leave\n"
         "\t\t\tlocal barrel = if shot.External then nil else barrelFor(shot.Origin)\n"
         "\t\t\tif barrel == nil or not effects:MuzzleShot(barrel, shot.Origin, shot.Direction, shot.Color, shot.Rounds, shot.Scale ~= nil) then\n"
         "\t\t\t\tif not shot.External then\n"
         "\t\t\t\t\tcounters.MuzzleMisses += 1\n"
         "\t\t\t\tend\n"
         "\t\t\t\teffects:Muzzle(shot.Origin, shot.Direction, shot.Color, shot.Rounds, shot.Scale)\n"
         "\t\t\tend\n"
         "\t\tend\n"
         "\t\ttable.clear(muzzleQueue)\n"
         "\t\ttable.clear(barrelHints)\n"),
    ],
    "FXController.lua": [
        ("\t                                     (dry-fire wisp + click)\n",
         "\t                                     (dry-fire wisp + click)\n"
         "\t  * (muzzle shot, 2026-10-11) every local and remote gun shot hints ProjectileRenderer with the shooter's\n"
         "\t    visible barrel (its puppet's \"Muzzle\" attachment): the shot's muzzle shot rides it (reference/muzzle_vfx)\n"),
        after("local ShotCodec = require(ReplicatedStorage.Shared.Weapons.ShotCodec)\n",
              "local ShotVfxConfig = require(ReplicatedStorage.Shared.Config.ShotVfxConfig)\n"),
        before("local function onShotFired(payload: any)\n",
               "-- (muzzle shot, 2026-10-11) The shot of combatant `id` leaving `origin` comes out of its visible barrel (its puppet's\n"
               "-- \"Muzzle\" attachment: the held gun's tip, the first-person view gun's too): ProjectileRenderer plays the shot's\n"
               "-- muzzle shot there. Returns the barrel when it's that shot's (near `origin`).\n"
               "local function hintBarrel(id: number?, origin: Vector3): Attachment?\n"
               "\tlocal visuals = CharacterVisualController :: any\n"
               "\tif id == nil or type(visuals.GetAttachment) ~= \"function\" then\n"
               "\t\treturn nil\n"
               "\tend\n"
               "\tlocal ok, attachment = pcall(visuals.GetAttachment, visuals, id, \"Muzzle\")\n"
               "\tif not ok or typeof(attachment) ~= \"Instance\" or not (attachment :: Instance):IsA(\"Attachment\") then\n"
               "\t\treturn nil\n"
               "\tend\n"
               "\tlocal barrel = attachment :: Attachment\n"
               "\tif (barrel.WorldPosition - origin).Magnitude > ShotVfxConfig.MuzzleShot.MaxGap then\n"
               "\t\treturn nil -- not where this shot left (a parked puppet)\n"
               "\tend\n"
               "\tlocal renderer = ProjectileRenderer :: any\n"
               "\tif type(renderer.HintMuzzle) == \"function\" then\n"
               "\t\tpcall(renderer.HintMuzzle, renderer, origin, barrel)\n"
               "\tend\n"
               "\treturn barrel\n"
               "end\n\n"),
        ("\tif archetype == \"Charger\" and shooterId ~= nil then\n\t\tstopRemoteCharge(shooterId) -- the real shot ends the charge\n\tend\n",
         "\tif archetype == \"Charger\" and shooterId ~= nil then\n\t\tstopRemoteCharge(shooterId) -- the real shot ends the charge\n\tend\n"
         "\tif archetype ~= \"Roller\" and archetype ~= \"Slosher\" then\n"
         "\t\thintBarrel(shooterId, origin) -- (muzzle shot) a gun's shot leaves the shooter's visible barrel\n"
         "\tend\n"),
        ("\t\tif direction.Magnitude > 1e-3 then\n\t\t\tplayRecipe(\"MuzzleSplash\", shot.Origin, { Color = localColor(), Direction = direction.Unit, Local = true })\n\t\tend\n",
         "\t\tif direction.Magnitude > 1e-3 then\n"
         "\t\t\t-- (muzzle shot) the shot leaves the visible barrel: the renderer's muzzle shot rides it, the puff sits there\n"
         "\t\t\tlocal barrel = hintBarrel(localId(), shot.Origin :: Vector3)\n"
         "\t\t\tlocal at = if barrel ~= nil then barrel.WorldPosition else shot.Origin\n"
         "\t\t\tplayRecipe(\"MuzzleSplash\", at, { Color = localColor(), Direction = direction.Unit, Local = true })\n"
         "\t\tend\n"),
    ],
    "ShotVfxSpec.lua": [
        after("-- (death goo, 2026-10-09) goo bursts: strings, beads, trails, drips, two inks, floors and walls, thinning, the lens.\n",
              "-- (muzzle shot, 2026-10-11) a gun's muzzle shot on its barrel: the rig riding the gun, its flash / spikes / ring /\n"
              "-- streak, sizes per gun and in first person, the fallback off its barrel, one rig per barrel, tiers, drips, cleanup.\n"),
        before("\tt.describe(\"ShotVfx tiers and cleanup\", function()\n", part("spec_muzzle.lua")),
    ],
}

results = {}
for name, edits in CHANGES.items():
    text = load(name)
    for anchor, replacement in [(e[0], e[1]) for e in edits]:
        text = patch(text, anchor, replacement, name + ": " + anchor.strip().splitlines()[0][:60])
    results[name] = text

os.makedirs(OUT, exist_ok=True)
for name, text in results.items():
    with open(os.path.join(OUT, name), "w") as f:
        f.write(text)
print("patched:", ", ".join(sorted(results)))
