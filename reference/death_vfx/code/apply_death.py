# Death goo burst (2026-10-09): re-applies the change to freshly pulled Studio sources.
#   python3 -I apply_death.py <pulled sources dir> <out dir>
# Pulled names: ShotVfxConfig, ShotVfx, ProjectileRenderer, FXConfig, FXController, PuppetAnimator,
# CharacterVisualConfig (.lua) and the specs ShotVfxSpec, QualitySpec, PuppetAnimatorSpec, PuppetSpec (.lua).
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


T = "\t"

# ------------------------------------------------------------------------------------------------ ShotVfxConfig
CFG = [
    ("\tDiveRipple / Bubbles sets, Sheen (reference/squid_vfx/CHANGES.md).\n",
     "\tDiveRipple / Bubbles sets, Sheen (reference/squid_vfx/CHANGES.md).\n"
     "\t(death goo, 2026-10-09) GooBursts (strings of ink-mesh globs led by heads with the ink trail: deaths), the Goo\n"
     "\ttrail, the tiers' Goo counts (reference/death_vfx/PLAN.md).\n",
     "header"),
    ("\tBodyBurst: { string }, -- burst emitters played on a body hit\n}\n",
     "\tBodyBurst: { string }, -- burst emitters played on a body hit\n"
     "\t-- (death goo) GooBurst counts: strings and beads (x the preset's), trails and drips on the heads, live goo bits\n"
     "\t-- (their own budget), full bursts at once (more are drawn thin)\n"
     "\tGoo: { StrandScale: number, BeadScale: number, Trails: boolean, Drips: boolean, MaxLive: number, MaxBursts: number },\n"
     "}\n",
     "tier type"),
    ("\t\tSuperJumpSelf = { Width = 0.7, Lifetime = 0.1 },\n",
     "\t\tSuperJumpSelf = { Width = 0.7, Lifetime = 0.1 },\n"
     "\t\t-- (death goo) a goo string's head: a short streak while it flies out, next to nothing once it hangs\n"
     "\t\tGoo = { Width = 0.8, Lifetime = 0.16 },\n",
     "trail preset"),
    ("\t-- Areas of rising ink (ShotVfx:Field), refreshed every frame while they show.\n",
     part("cfg_goo.lua") + "\t-- Areas of rising ink (ShotVfx:Field), refreshed every frame while they show.\n",
     "goo presets"),
    ("\t\t\tMaxBanks = 4,\n\t\t\tBodyBurst = { \"Swirl\", \"BurstSplat\" },\n",
     "\t\t\tMaxBanks = 4,\n\t\t\tBodyBurst = { \"Swirl\", \"BurstSplat\" },\n"
     "\t\t\tGoo = { StrandScale = 0.42, BeadScale = 0.34, Trails = false, Drips = false, MaxLive = 60, MaxBursts = 2 },\n",
     "low goo"),
    ("\t\t\tMaxBanks = 6,\n\t\t\tBodyBurst = { \"Swirl\", \"BurstSplat\", \"SparksLinger\", \"Specs\" },\n",
     "\t\t\tMaxBanks = 6,\n\t\t\tBodyBurst = { \"Swirl\", \"BurstSplat\", \"SparksLinger\", \"Specs\" },\n"
     "\t\t\tGoo = { StrandScale = 0.67, BeadScale = 0.67, Trails = true, Drips = false, MaxLive = 140, MaxBursts = 3 },\n",
     "medium goo"),
    ("\t\t\tMaxBanks = 8,\n\t\t\tBodyBurst = { \"Swirl\", \"BurstSplat\", \"SparksLinger\", \"Specs\" },\n",
     "\t\t\tMaxBanks = 8,\n\t\t\tBodyBurst = { \"Swirl\", \"BurstSplat\", \"SparksLinger\", \"Specs\" },\n"
     "\t\t\tGoo = { StrandScale = 1, BeadScale = 1, Trails = true, Drips = true, MaxLive = 260, MaxBursts = 3 },\n",
     "high goo"),
]

# ------------------------------------------------------------------------------------------------ ShotVfx
VFX = [
    ("\t\tvfx:Globs(position, direction, color, count, scale?, speed?, spread?, land?) -> number   -- (VFX audit)\n",
     "\t\tvfx:Globs(position, direction, color, count, scale?, speed?, spread?, land?) -> number   -- (VFX audit)\n"
     "\t\tvfx:GooBurst(position, axis?, color, altColor?, preset, scale?, cameraSafe?) -> number   -- (death goo)\n",
     "api"),
    ("\tPure helpers (specs): sequence, inkSequence, scaleFor, bucketFor, coneDirection, scaleCount, paintTint.\n",
     "\tPure helpers (specs): sequence, inkSequence, scaleFor, bucketFor, coneDirection, scaleCount, paintTint,\n"
     "\tgooDirection, awayFrom.\n",
     "helpers doc"),
    ("\t`land` ends each glob where it falls back through the surface it burst out of.\n",
     "\t`land` ends each glob where it falls back through the surface it burst out of.\n"
     "\t(death goo, 2026-10-09) GooBurst: strings of ink-mesh globs, each led by a head carrying the round's ink trail and\n"
     "\tshedding goo drips, the beads strung out behind it; drag slows them and they hang (deaths; GooBursts presets; goo\n"
     "\tbits have their own budget, the tier's Goo.MaxLive; reference/death_vfx).\n",
     "header"),
    ("\tOrbs: number, -- charge orbs showing\n",
     "\tOrbs: number, -- charge orbs showing\n"
     "\tGoo: number, -- (death goo) live goo bits (heads and beads)\n"
     "\tGooSpawned: number,\n"
     "\tGooBursts: number, -- goo bursts played\n"
     "\tGooThinned: number, -- ... of them drawn thin (far away, or MaxBursts already showing)\n",
     "stats type"),
    ("\tPlaneNormal: Vector3?,\n}\n",
     "\tPlaneNormal: Vector3?,\n"
     "\tGoo: boolean, -- (death goo) a goo string's head or bead (counted in its own budget)\n"
     "\tSerial: number, -- new every time the bit is taken, 0 once dropped (goo heads check theirs is still the same)\n"
     "\tDrag: number, -- 1/s (goo: it slows and hangs)\n"
     "\tStretch: number?, -- (goo) drawn this long along its flight at full speed (x its size)\n"
     "\tSpeed0: number, -- (goo) its launch speed\n"
     "\tHideNear: number?, -- (goo, the victim's own view) not drawn within this many studs of the camera\n"
     "}\n"
     "\n"
     "-- (death goo) A goo string's head: its bit (while the serial matches), its trail carrier and its drips.\n"
     "type GooHead = {\n"
     "\tBit: Bit,\n"
     "\tSerial: number,\n"
     "\tKey: string?, -- the trail's carrier (nil: no trail, or dropped)\n"
     "\tTrail: string,\n"
     "\tColor: Color3,\n"
     "\tDripStyle: string?,\n"
     "\tDripEvery: number,\n"
     "\tDripIn: number,\n"
     "\tDripWidth: number,\n"
     "}\n",
     "bit type"),
    ("\tGlobs: (self: ShotVfx, position: Vector3, direction: Vector3, color: Color3, count: number, scale: number?, speed: { number }?, spread: number?) -> number,\n",
     "\tGlobs: (self: ShotVfx, position: Vector3, direction: Vector3, color: Color3, count: number, scale: number?, speed: { number }?, spread: number?, land: boolean?) -> number,\n"
     "\tGooBurst: (self: ShotVfx, position: Vector3, axis: Vector3?, color: Color3, altColor: Color3?, preset: string, scale: number?, cameraSafe: boolean?) -> number,\n",
     "export type"),
    ("local MAX_POOLED_BITS = 200\n",
     "local MAX_POOLED_BITS = 360 -- (death goo, was 200) globs + drips + goo bits waiting for reuse\n",
     "pool size"),
    ("\t_stats: { Impacts: number, Lite: number, Culled: number, Emitted: number, DripsSpawned: number, BlobsSpawned: number },\n",
     "\t_stats: {\n"
     "\t\tImpacts: number,\n"
     "\t\tLite: number,\n"
     "\t\tCulled: number,\n"
     "\t\tEmitted: number,\n"
     "\t\tDripsSpawned: number,\n"
     "\t\tBlobsSpawned: number,\n"
     "\t\tGooSpawned: number,\n"
     "\t\tGooBursts: number,\n"
     "\t\tGooThinned: number,\n"
     "\t},\n",
     "self stats type"),
    ("\t_fieldPool: { Field },\n",
     "\t_fieldPool: { Field },\n"
     "\t_goo: number, -- (death goo) live goo bits\n"
     "\t_gooHeads: { GooHead },\n"
     "\t_gooBursts: { number }, -- when each goo burst showing ends (Step clock)\n"
     "\t_gooSerial: number,\n"
     "\t_bitSerial: number,\n",
     "self type"),
    ("\t\t_stats = { Impacts = 0, Lite = 0, Culled = 0, Emitted = 0, DripsSpawned = 0, BlobsSpawned = 0 },\n",
     "\t\t_stats = {\n"
     "\t\t\tImpacts = 0,\n"
     "\t\t\tLite = 0,\n"
     "\t\t\tCulled = 0,\n"
     "\t\t\tEmitted = 0,\n"
     "\t\t\tDripsSpawned = 0,\n"
     "\t\t\tBlobsSpawned = 0,\n"
     "\t\t\tGooSpawned = 0,\n"
     "\t\t\tGooBursts = 0,\n"
     "\t\t\tGooThinned = 0,\n"
     "\t\t},\n",
     "ctor stats"),
    ("\t\t_fieldPool = {},\n",
     "\t\t_fieldPool = {},\n"
     "\t\t_goo = 0,\n"
     "\t\t_gooHeads = {},\n"
     "\t\t_gooBursts = {},\n"
     "\t\t_gooSerial = 0,\n"
     "\t\t_bitSerial = 0,\n",
     "ctor"),
    ("\t\t\tGravity = 0,\n\t\t\tShrink = 0.4,\n\t\t}\n",
     "\t\t\tGravity = 0,\n\t\t\tShrink = 0.4,\n"
     "\t\t\tGoo = false,\n"
     "\t\t\tSerial = 0,\n"
     "\t\t\tDrag = 0,\n"
     "\t\t\tSpeed0 = 1,\n"
     "\t\t}\n",
     "new bit"),
    ("\ttaken.Age = 0\n\treturn taken\nend\n",
     "\ttaken.Age = 0\n"
     "\ttaken.Goo = false\n"
     "\ttaken.Drag = 0\n"
     "\ttaken.Stretch = nil\n"
     "\ttaken.Speed0 = 1\n"
     "\ttaken.HideNear = nil\n"
     "\tself._bitSerial += 1\n"
     "\ttaken.Serial = self._bitSerial\n"
     "\treturn taken\nend\n",
     "take bit"),
    ("\tif bit.Glob then\n\t\tself._blobs = math.max(0, self._blobs - 1)\n\telse\n",
     "\tbit.Serial = 0 -- (death goo) a goo head whose bit this was sees it gone\n"
     "\tif bit.Goo then\n\t\tself._goo = math.max(0, self._goo - 1)\n"
     "\telseif bit.Glob then\n\t\tself._blobs = math.max(0, self._blobs - 1)\n\telse\n",
     "drop bit"),
    ("\t\tif bit.Glob == glob and (oldest == nil or bit.Age > self._bits[oldest :: number].Age) then\n",
     "\t\tif bit.Glob == glob and not bit.Goo and (oldest == nil or bit.Age > self._bits[oldest :: number].Age) then\n",
     "make room"),
    ("------------------------------------------------------------------------------------------------\n-- Frame step\n",
     part("vfx_goo.lua") + "------------------------------------------------------------------------------------------------\n-- Frame step\n",
     "goo section"),
    ("\t-- drips and globs\n\tindex = 1\n",
     "\t-- drips and globs (and goo)\n"
     "\tlocal gooCamera = if self._goo > 0 then cameraPosition(self) else nil\n"
     "\tindex = 1\n",
     "step camera"),
    ("\t\tlocal velocity = bit.Velocity - Vector3.new(0, bit.Gravity * step, 0)\n"
     "\t\tlocal position = bit.Position + (bit.Velocity + velocity) * 0.5 * step\n",
     "\t\tlocal velocity = bit.Velocity - Vector3.new(0, bit.Gravity * step, 0)\n"
     "\t\tif bit.Drag > 0 then\n"
     "\t\t\tvelocity *= math.exp(-bit.Drag * step) -- (death goo) goo slows and hangs\n"
     "\t\tend\n"
     "\t\tlocal position = bit.Position + (bit.Velocity + velocity) * 0.5 * step\n",
     "step drag"),
    ("\t\t\tbit.Mesh.Scale = bit.Size * k\n"
     "\t\t\ttable.insert(parts, bit.Part)\n"
     "\t\t\ttable.insert(cframes, if velocity.Magnitude > 1e-3 then CFrame.lookAt(position, position + velocity) else CFrame.new(position))\n",
     "\t\t\tlocal scale = bit.Size * k\n"
     "\t\t\tlocal stretch = bit.Stretch\n"
     "\t\t\tif stretch ~= nil then\n"
     "\t\t\t\t-- (death goo) long along its flight while fast, round once it hangs\n"
     "\t\t\t\tscale = Vector3.new(scale.X, scale.Y, scale.Z * (1 + (stretch - 1) * math.min(1, velocity.Magnitude / bit.Speed0)))\n"
     "\t\t\tend\n"
     "\t\t\tbit.Mesh.Scale = scale\n"
     "\t\t\ttable.insert(parts, bit.Part)\n"
     "\t\t\tlocal hideNear = bit.HideNear\n"
     "\t\t\tif hideNear ~= nil and gooCamera ~= nil and (position - gooCamera).Magnitude < hideNear then\n"
     "\t\t\t\ttable.insert(cframes, HIDDEN) -- (death goo) the victim's own view: nothing right at the lens\n"
     "\t\t\telse\n"
     "\t\t\t\ttable.insert(cframes, if velocity.Magnitude > 1e-3 then CFrame.lookAt(position, position + velocity) else CFrame.new(position))\n"
     "\t\t\tend\n",
     "step draw"),
    ("\t-- charger ribbons\n",
     "\tstepGooHeads(self, step, gooCamera)\n\t-- charger ribbons\n",
     "step heads"),
    ("\tself._drips = 0\n\tself._blobs = 0\n",
     "\tself._drips = 0\n\tself._blobs = 0\n"
     "\tself._goo = 0\n"
     "\ttable.clear(self._gooHeads)\n"
     "\ttable.clear(self._gooBursts)\n",
     "clear"),
    ("\t\tBlobsSpawned = self._stats.BlobsSpawned,\n",
     "\t\tBlobsSpawned = self._stats.BlobsSpawned,\n"
     "\t\tGoo = self._goo,\n"
     "\t\tGooSpawned = self._stats.GooSpawned,\n"
     "\t\tGooBursts = self._stats.GooBursts,\n"
     "\t\tGooThinned = self._stats.GooThinned,\n",
     "stats"),
]

# ------------------------------------------------------------------------------------------------ ProjectileRenderer
RENDERER = [
    ("\tgetVfx():Globs(position, direction, color, count, scale, speed, spread, land == true)\nend\n",
     "\tgetVfx():Globs(position, direction, color, count, scale, speed, spread, land == true)\nend\n"
     "\n"
     "-- (death goo, 2026-10-09) A burst of goo strings (a ShotVfxConfig.GooBursts preset) out of `position`, spread around\n"
     "-- `axis` (the floor's or wall's normal; nil = every way), a share of them in `altColor`; `cameraSafe`: the victim's\n"
     "-- own view (no string at the camera, nothing at the lens).\n"
     "function ProjectileRenderer:PlayInkGoo(position: Vector3, axis: Vector3?, color: Color3, altColor: Color3?, preset: string, scale: number?, cameraSafe: boolean?)\n"
     "\tif typeof(position) ~= \"Vector3\" or (axis ~= nil and typeof(axis) ~= \"Vector3\") or typeof(color) ~= \"Color3\" then\n"
     "\t\terror(\"ProjectileRenderer:PlayInkGoo: expected (Vector3, Vector3?, Color3, Color3?, string, number?, boolean?)\", 2)\n"
     "\tend\n"
     "\tif (altColor ~= nil and typeof(altColor) ~= \"Color3\") or type(preset) ~= \"string\" then\n"
     "\t\terror(\"ProjectileRenderer:PlayInkGoo: expected (Vector3, Vector3?, Color3, Color3?, string, number?, boolean?)\", 2)\n"
     "\tend\n"
     "\tgetVfx():GooBurst(position, axis, color, altColor, preset, if type(scale) == \"number\" then scale else nil, cameraSafe == true)\n"
     "end\n",
     "play ink goo"),
]

# ------------------------------------------------------------------------------------------------ FXConfig
OLD_DEATH = """		-- A character bursting into the killer's ink (CharacterVisualController.Burst): the burst Part at full size
		-- (swirl, splat, sparks, specks), ink globs thrown up, a swirl ripple and a ring of globs on the ground.
		DeathBurst = {
			Critical = true,
			Sound = "SplatBig",
			SoundVolume = 1,
			Lines = {
				{ Style = "Mist", Count = 3, Speed = { 2, 5 }, Spread = 80, Direction = "Up", MinQuality = 2 },
			},
			Ink = {
				{ Kind = "Set", Set = "Body", Scale = 1.8, Direction = "Up" },
				{ Kind = "Globs", Count = 9, Speed = { 10, 20 }, Spread = 75, Direction = "Up", Scale = 1.3 },
				{ Kind = "Set", Set = "JumpRipple", Scale = 1.8, Direction = "Up", Ground = true },
				{ Kind = "Ring", Radius = 5, Direction = "Up", Ground = true, MinQuality = 2 },
			},
		},
"""
NEW_DEATH = """		-- A character bursting into ink (CharacterVisualController.Burst, after its swell; since 2026-10-09 the user's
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
"""
FXCONFIG = [
    ("\t(reference/squid_vfx/CHANGES.md).\n\tOwner: Chat 19.\n",
     "\t(reference/squid_vfx/CHANGES.md).\n"
     "\t(death goo, 2026-10-09, the user's death video) DeathBurst: the burst Part, goo strings (Ink Kind \"Goo\": a\n"
     "\tShotVfxConfig.GooBursts preset), a ripple on the victim's floor or wall and a mist (reference/death_vfx/PLAN.md).\n"
     "\tOwner: Chat 19.\n",
     "header"),
    ("\tKind: string, -- \"Set\" (a ShotVfxConfig.Sets set), \"Splat\" (an impact), \"Globs\", \"Ring\", \"Drip\"",
     "\tKind: string, -- \"Set\" (a ShotVfxConfig.Sets set), \"Splat\" (an impact), \"Globs\", \"Ring\", \"Drip\", \"Goo\" (death goo)",
     "kind doc"),
    ("\tChance: number?, -- (squid) the share of plays that draw this line (0..1; nil = every play)\n",
     "\tChance: number?, -- (squid) the share of plays that draw this line (0..1; nil = every play)\n"
     "\tPreset: string?, -- (death goo) Kind \"Goo\": a ShotVfxConfig.GooBursts preset\n",
     "preset field"),
    (OLD_DEATH, NEW_DEATH, "death recipe"),
]

# ------------------------------------------------------------------------------------------------ FXController
FX_PLAY_DEATH_OLD = """-- (KillRewards.forAssist), once per event (noteCoins worked the amounts out when the event arrived).
local function playDeathBurst(victimId: number, position: Vector3, color: Color3, event: any?)
	table.insert(recentBursts, { Position = position, At = os.clock() })
	playRecipe("DeathBurst", position, { Color = color, Critical = true, Local = victimId == localId() })
"""
FX_PLAY_DEATH_NEW = """-- (KillRewards.forAssist), once per event (noteCoins worked the amounts out when the event arrived).
-- (death goo, 2026-10-09) `altColor`: the victim's own ink, a third of the goo strings (when someone splatted them).
-- The burst finds the floor or wall the victim was on: the goo bursts out of it and the ripple lies on it (none: a
-- death in the air, the strings spread every way); the victim's own view keeps the goo off the lens.
local function playDeathBurst(victimId: number, position: Vector3, color: Color3, event: any?, altColor: Color3?)
	table.insert(recentBursts, { Position = position, At = os.clock() })
	local isLocal = victimId == localId()
	local surface, normal = squidSurface(position, nil, true, DEATH_FLOOR_REACH)
	playRecipe("DeathBurst", position, {
		Color = color,
		Critical = true,
		Local = isLocal,
		Normal = normal,
		GroundAt = surface,
		Airborne = surface == nil,
		AltColor = if altColor ~= nil and altColor ~= color then altColor else nil,
		CameraSafe = isLocal,
	})
"""
FX_ONBURST_OLD = """	if pending and not pending.Consumed and now - pending.At <= DEATHS.EventWindow then
		pending.Consumed = true
		playDeathBurst(victimId, position, FeedbackMap.deathColor(pending.KillerColor, hostileColor(victimId), victimColor), pending.Event)
		return
	end
"""
FX_ONBURST_NEW = """	if pending and not pending.Consumed and now - pending.At <= DEATHS.EventWindow then
		pending.Consumed = true
		local altColor = if pending.KillerColor ~= nil then victimColor else nil
		playDeathBurst(victimId, position, FeedbackMap.deathColor(pending.KillerColor, hostileColor(victimId), victimColor), pending.Event, altColor)
		return
	end
	if pending and pending.Consumed and now - pending.At <= DEATHS.EventWindow then
		return -- (death goo) this death already burst where the elimination said (its puppet's Burst came late)
	end
"""
FXCONTROLLER = [
    ("local SQUID_WALL_REACH = 4\n",
     "local SQUID_WALL_REACH = 4\n"
     "local DEATH_FLOOR_REACH = 6 -- (death goo) a kid's chest (UpperTorso ~3.3 over the feet) + its swell: the floor ray reaches this far\n"
     "local DEATH_CHEST_LIFT = 3 -- (death goo) an elimination's own position is the feet: a burst there starts at the chest\n",
     "death constants"),
    ("\tCount: number?, -- (squid VFX) multiplies the Ink lines' glob counts only (far remote splashes)\n",
     "\tCount: number?, -- (squid VFX) multiplies the Ink lines' glob counts only (far remote splashes)\n"
     "\tGroundAt: Vector3?, -- (death goo) Ground lines play here (the floor or wall the caller found), no raycast\n"
     "\tAirborne: boolean?, -- (death goo) nothing near: goo strings spread every way\n"
     "\tAltColor: Color3?, -- (death goo) the goo strings' second ink (the victim's own)\n"
     "\tCameraSafe: boolean?, -- (death goo) the victim's own view: goo kept off the lens\n",
     "options"),
    ("\t\telseif kind == \"Drip\" then\n",
     "\t\telseif kind == \"Goo\" and line.Preset ~= nil then\n"
     "\t\t\t-- (death goo) strings of goo around the surface's normal (in the air: every way)\n"
     "\t\t\tlocal axis = if options.Airborne then nil else direction\n"
     "\t\t\tProjectileRenderer:PlayInkGoo(origin, axis, color, options.AltColor, line.Preset :: string, scale, options.CameraSafe)\n"
     "\t\telseif kind == \"Drip\" then\n",
     "goo line"),
    ("\t\t\t\tif line.Ground and not options.Surface then\n",
     "\t\t\t\tif line.Ground and options.GroundAt ~= nil then\n"
     "\t\t\t\t\torigin = options.GroundAt :: Vector3\n"
     "\t\t\t\telseif line.Ground and not options.Surface then\n",
     "ground at", 2),
    (FX_PLAY_DEATH_OLD, FX_PLAY_DEATH_NEW, "play death burst"),
    (FX_ONBURST_OLD, FX_ONBURST_NEW, "on burst"),
    ("\t\tplayDeathBurst(victimId, waiting.Position, FeedbackMap.deathColor(killerColor, hostileColor(victimId), waiting.VictimColor), event)\n",
     "\t\tlocal altColor = if killerColor ~= nil then waiting.VictimColor else nil\n"
     "\t\tplayDeathBurst(victimId, waiting.Position, FeedbackMap.deathColor(killerColor, hostileColor(victimId), waiting.VictimColor), event, altColor)\n",
     "waiting burst"),
    ("\t\t\tplayDeathBurst(victimId, position, FeedbackMap.deathColor(killerColor, hostileColor(victimId), COLORS.Neutral), event)\n",
     "\t\t\tlocal altColor = if killerColor ~= nil then combatantColor(victimId) else nil\n"
     "\t\t\tlocal chest = position + Vector3.new(0, DEATH_CHEST_LIFT, 0) -- (death goo) the event's position is the feet\n"
     "\t\t\tplayDeathBurst(victimId, chest, FeedbackMap.deathColor(killerColor, hostileColor(victimId), COLORS.Neutral), event, altColor)\n",
     "fallback burst"),
]

# squidSurface moves up, before the deaths (playDeathBurst calls it; a Luau local must be declared first)
SURFACE_START = "-- (squid VFX, 2026-10-08) Where a squid's ink splash sits:"
SURFACE_END = "\treturn nil, nil\nend\n\n-- (squid VFX) A squid splash recipe"
DEATHS_HEADER = ("------------------------------------------------------------------------------------------------\n"
                 "-- Deaths: the elimination event (killer) and the puppet's Burst (position) are joined here\n")


def move_surface(text):
    start = text.find(SURFACE_START)
    if start < 0 or text.count(SURFACE_START) != 1:
        raise SystemExit("FXController: squidSurface start not found exactly once")
    end = text.find(SURFACE_END, start)
    if end < 0:
        raise SystemExit("FXController: squidSurface end not found")
    end += len("\treturn nil, nil\nend\n\n")
    block = text[start:end]
    if "local function squidSurface(" not in block or block.count("local function") != 1:
        raise SystemExit("FXController: unexpected squidSurface block")
    text = text[:start] + text[end:]
    old_head = ("-- (squid VFX, 2026-10-08) Where a squid's ink splash sits: the floor within SQUID_FLOOR_REACH under `position`, else\n"
                "-- (a wall swimmer, when `walls`) the nearest wall within SQUID_WALL_REACH around it. Returns the point and the\n"
                "-- surface's normal, or nil when neither is near.\n")
    new_head = ("-- (squid VFX, 2026-10-08; deaths since 2026-10-09) Where a squid's ink splash or a death burst sits: the floor\n"
                "-- within SQUID_FLOOR_REACH under `position`, else (a wall swimmer, when `walls`) the nearest wall within\n"
                "-- SQUID_WALL_REACH around it. Returns the point and the surface's normal, or nil when neither is near.\n")
    if block.count(old_head) != 1:
        raise SystemExit("FXController: unexpected squidSurface comment")
    block = block.replace(old_head, new_head)
    for a, b in [
        ("local function squidSurface(position: Vector3, velocity: Vector3?, walls: boolean): (Vector3?, Vector3?)\n",
         "-- `floorReach`: how far below it looks for the floor (default SQUID_FLOOR_REACH; deaths DEATH_FLOOR_REACH).\n"
         "local function squidSurface(position: Vector3, velocity: Vector3?, walls: boolean, floorReach: number?): (Vector3?, Vector3?)\n"),
        ("Vector3.new(0, -(SQUID_FLOOR_REACH + 0.5), 0), groundParams)",
         "Vector3.new(0, -((floorReach or SQUID_FLOOR_REACH) + 0.5), 0), groundParams)"),
    ]:
        if block.count(a) != 1:
            raise SystemExit("FXController: squidSurface anchor: " + a[:60])
        block = block.replace(a, b)
    return patch(text, DEATHS_HEADER, block + DEATHS_HEADER, "FXController: deaths header")


# ------------------------------------------------------------------------------------------------ PuppetAnimator
ANIM_NONE_OLD = """	if newShown ~= oldShown then
		if newShown == "None" then
			if newId == ID.Dead and oldShown ~= "None" then
				pushEvent(self, "Died")
			end
			self._gesture = nil
			self._frame.KidPresence, self._frame.SquidPresence = 0, 0
		elseif oldShown == "None" then
"""
ANIM_NONE_NEW = """	local swelling = false
	if newShown ~= oldShown then
		if newShown == "None" then
			if self._deathT ~= nil then
				finishSwell(self, true) -- (death goo) left Dead during the swell: it pops now
			elseif newId == ID.Dead and oldShown ~= "None" then
				if DEATH ~= nil and DEATH.SwellTime > 0 and self._initialized and not oldInfo.Submerged then
					-- (death goo, 2026-10-09) a quick swell before the pop: the form stays shown DEATH.SwellTime longer,
					-- puffing up; Step then hides it and fires "Died" (the ink bursts out of it). A submerged squid pops
					-- at once: posed in the Dead state, it would surface (and leave its wall) for the swell
					self._deathT = 0
					swelling = true
				else
					pushEvent(self, "Died")
				end
			end
			if not swelling then
				self._gesture = nil
				self._frame.KidPresence, self._frame.SquidPresence = 0, 0
			end
		elseif oldShown == "None" then
"""
ANIM = [
    ("\t\t_spawnT: number,\n",
     "\t\t_spawnT: number,\n"
     "\t\t_deathT: number?, -- (death goo) seconds into the swell before the pop (nil: none)\n",
     "type"),
    ("local SPAWN = CFG.Spawn\n",
     "local SPAWN = CFG.Spawn\n"
     "local DEATH = (CFG :: any).Death -- (death goo) the swell before the pop (nil: hide at once)\n",
     "config"),
    ("local function onStateChanged(self: PuppetAnimator, newId: number, oldId: number)\n",
     "-- (death goo, 2026-10-09) The swell is over (or cut short): \"Died\" fires (the ink bursts out); `hide` hides the\n"
     "-- form (not when the combatant is already alive again).\n"
     "local function finishSwell(self: PuppetAnimator, hide: boolean)\n"
     "\tself._deathT = nil\n"
     "\tpushEvent(self, \"Died\")\n"
     "\tif hide then\n"
     "\t\tself._gesture = nil\n"
     "\t\tself._frame.KidPresence, self._frame.SquidPresence = 0, 0\n"
     "\t\tself.Shown = \"None\"\n"
     "\tend\n"
     "end\n"
     "\n"
     "local function onStateChanged(self: PuppetAnimator, newId: number, oldId: number)\n",
     "finish swell"),
    (ANIM_NONE_OLD, ANIM_NONE_NEW, "none branch"),
    ("\t\t\tstartFormSwap(self, newShown, oldId)\n\t\tend\n\t\tself.Shown = newShown\n\tend\n",
     "\t\t\tstartFormSwap(self, newShown, oldId)\n\t\tend\n\t\tif not swelling then\n\t\t\tself.Shown = newShown\n\t\tend\n\tend\n",
     "shown"),
    ("\tself._spawnT = math.huge\n",
     "\tself._spawnT = math.huge\n\tself._deathT = nil\n",
     "reset"),
    ("\tself._initialized = true\n\n\tif not input.HasRoot then\n",
     "\t-- (death goo) the swell before the pop: over after DEATH.SwellTime, or at once without a root to draw\n"
     "\tlocal swellT = self._deathT\n"
     "\tif swellT ~= nil then\n"
     "\t\tswellT += dt\n"
     "\t\tself._deathT = swellT\n"
     "\t\tif self._stateId ~= ID.Dead then\n"
     "\t\t\tfinishSwell(self, false) -- alive again already (never in play): the ink still bursts\n"
     "\t\telseif swellT >= DEATH.SwellTime or not input.HasRoot then\n"
     "\t\t\tfinishSwell(self, true)\n"
     "\t\tend\n"
     "\tend\n"
     "\tself._initialized = true\n\n\tif not input.HasRoot then\n",
     "step swell"),
    ("\t\tspawnScale = math.max(0, AnimMath.easeOutBack(self._spawnT / SPAWN.PopTime, SPAWN.PopOvershoot))\n\tend\n",
     "\t\tspawnScale = math.max(0, AnimMath.easeOutBack(self._spawnT / SPAWN.PopTime, SPAWN.PopOvershoot))\n\tend\n"
     "\tlocal swelling = self._deathT\n"
     "\tif swelling ~= nil then\n"
     "\t\t-- (death goo) puffing up before the pop\n"
     "\t\tspawnScale *= 1 + DEATH.Swell * AnimMath.easeOut(math.min(1, swelling / DEATH.SwellTime))\n"
     "\tend\n",
     "swell scale"),
]

VISCFG = [
    ("\t\tFlashFillTransparency = 0.35,\n\t},\n",
     "\t\tFlashFillTransparency = 0.35,\n\t},\n"
     "\t-- (death goo, 2026-10-09) a splatted character puffs up this much (x its size) for SwellTime seconds, then pops\n"
     "\t-- into its death burst (PuppetAnimator; reference/death_vfx/PLAN.md D2)\n"
     "\tDeath = {\n"
     "\t\tSwellTime = 0.1,\n"
     "\t\tSwell = 0.18,\n"
     "\t},\n",
     "death block"),
]

# ------------------------------------------------------------------------------------------------ specs
SHOTSPEC = [
    ("-- (squid, 2026-10-08) the squid sets (pale swirl rings, bubbles) and globs that land back in their surface.\n",
     "-- (squid, 2026-10-08) the squid sets (pale swirl rings, bubbles) and globs that land back in their surface.\n"
     "-- (death goo, 2026-10-09) goo bursts: strings, beads, trails, drips, two inks, floors and walls, thinning, the lens.\n",
     "header"),
    ("\tt.describe(\"ShotVfx tiers and cleanup\", function()\n",
     part("spec_goo.lua") + "\tt.describe(\"ShotVfx tiers and cleanup\", function()\n",
     "goo block"),
]
QUALITYSPEC = [
    ("\t\t\tlocal kinds = { Set = true, Splat = true, Globs = true, Ring = true, Drip = true }\n",
     "\t\t\tlocal kinds = { Set = true, Splat = true, Globs = true, Ring = true, Drip = true, Goo = true }\n",
     "kinds"),
    ("\t\t\t\t\tif line.DripStyle ~= nil and styles[line.DripStyle] == nil then\n",
     "\t\t\t\t\tif line.Kind == \"Goo\" and (ShotVfxConfig.GooBursts :: any)[line.Preset] == nil then\n"
     "\t\t\t\t\t\tt.fail(string.format(\"recipe %s: unknown goo preset %s\", name, tostring(line.Preset)))\n"
     "\t\t\t\t\tend\n"
     "\t\t\t\t\tif line.DripStyle ~= nil and styles[line.DripStyle] == nil then\n",
     "goo preset check"),
    ("\t\tt.it(\"every recipe line names a style and every style has valid sequences\", function()\n",
     part("spec_quality_death.lua") + "\t\tt.it(\"every recipe line names a style and every style has valid sequences\", function()\n",
     "death test"),
]
ANIMSPEC_OLD = """		t.it("hides instantly and fires Died once", function()
			local anim = PuppetAnimator.new()
			anim:Reset(ID.KidGround)
			anim:Step(input(ID.KidGround, Vector3.zero))
			anim:Step(input(ID.Dead, Vector3.zero))
			t.expect(anim.Hidden).toBe(true)
			t.expect(anim.KidVisible).toBe(false)
			t.expect(hasEvent(anim, "Died")).toBe(true)
			anim:Step(input(ID.Dead, Vector3.zero))
			t.expect(hasEvent(anim, "Died")).toBe(false)
		end)
"""
ANIMSPEC = [
    (ANIMSPEC_OLD, part("spec_anim_death.lua"), "died test"),
]
PUPPETSPEC = [
    ("\t\t\tpuppet.StateId = ID.Dead\n\t\t\tstep(puppet, ctx, 1)\n\t\t\tt.expect(ctx.Count).toBe(0)\n",
     "\t\t\tpuppet.StateId = ID.Dead\n"
     "\t\t\t-- (death goo, 2026-10-09) the body swells a moment before it pops\n"
     "\t\t\tstep(puppet, ctx, math.ceil((CharacterVisualConfig :: any).Death.SwellTime / DT) + 2)\n"
     "\t\t\tt.expect(ctx.Count).toBe(0)\n",
     "dead test"),
]

CHANGES = {
    "ShotVfxConfig.lua": CFG,
    "ShotVfx.lua": VFX,
    "ProjectileRenderer.lua": RENDERER,
    "FXConfig.lua": FXCONFIG,
    "FXController.lua": FXCONTROLLER,
    "PuppetAnimator.lua": ANIM,
    "CharacterVisualConfig.lua": VISCFG,
    "ShotVfxSpec.lua": SHOTSPEC,
    "QualitySpec.lua": QUALITYSPEC,
    "PuppetAnimatorSpec.lua": ANIMSPEC,
    "PuppetSpec.lua": PUPPETSPEC,
}

only = set(sys.argv[3:])  # optional: only these files
results = {}
for name, edits in CHANGES.items():
    if only and name not in only:
        continue
    text = load(name)
    if name == "FXController.lua":
        text = move_surface(text)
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
