# settings-audio (2026-10-15): the exact multi_edit hunks for the Weapons / Movement buses.
# Applies them to before/ copies (each old string must match exactly once, in order), writes the expected
# results to expected/ and the hunk lists to hunks/<file>.json (pasted into multi_edit), prints checksums.
import json, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BEFORE, EXPECTED, HUNKS = (os.path.join(ROOT, d) for d in ("before", "expected", "hunks"))
os.makedirs(EXPECTED, exist_ok=True)
os.makedirs(HUNKS, exist_ok=True)


def checksum(text):
    h = 0
    for b in text.encode("utf-8"):
        h = (h * 31 + b) % 4294967296
    return h


WEAPON_CUES = [
    "ShootShooter", "ShootDualies", "ShootSplatling", "ShootBlaster", "BlasterPump", "BlasterBoom",
    "ShootShotgun", "ShootBurst", "ShootRocket", "RocketBoom", "ShootPistol", "ShootCharger",
    "ChargerCharge", "ChargerFull", "RollerFlick", "RollLoop", "DodgeRoll", "SloshThrow", "SloshLand",
    "SplatlingSpin", "SplatlingReady", "SplatlingWind", "EmptyClick", "WeaponSwitch", "ReloadStart", "ReloadEnd",
]
MOVEMENT_CUES = [
    "SquidIn", "SquidOut", "SwimSplash", "SwimLoop", "ClimbLoop", "Jump", "Land", "StepDry", "StepInk",
    "StepEnemy", "EnemyInkSizzle",
]


def cue_hunks(src, names, bus):
    out = []
    for name in names:
        m = re.search(r"^\t(" + name + r" +=\s+(?:cue|loop)\(\"[A-Za-z]+\",\s*\"SFX\",)", src, re.M)
        assert m, name
        old = m.group(1)
        out.append((old, old.replace('"SFX",', '"%s",' % bus)))
    return out


def config_hunks(src):
    h = [
        ("Pitch = base PlaybackSpeed, Bus = SFX | UI | Music, Loop = only through StartLoop,",
         "Pitch = base PlaybackSpeed, Bus = SFX | UI | Music | Weapons | Movement, Loop = only through StartLoop,"),
        ("the player's MasterVolume / SfxVolume / MusicVolume settings through the INKWAVE taper (v^1.5).",
         "the player's MasterVolume / SfxVolume / MusicVolume settings through the INKWAVE taper (v^1.5).\n"
         "\t(2026-10-15, InkShot Settings) Weapon cues play on the Weapons bus and movement cues on the Movement bus:\n"
         "\ttheir volume is SfxVolume (\"Effects\") x WeaponsVolume / MovementVolume, so at those settings' default 1\n"
         "\tthey sound exactly as they did on SFX. AudioController's SplitBuses attribute = false routes them back to\n"
         "\tSFX (the rollback; SplitBuses below)."),
        ('export type BusName = "SFX" | "UI" | "Music"',
         'export type BusName = "SFX" | "UI" | "Music" | "Weapons" | "Movement"'),
        ("-- weapons (Chat 07 / 12 call these for local shots; remote shots come from ShotFired)",
         "-- weapons (Chat 07 / 12 call these for local shots; remote shots come from ShotFired)\n"
         "\t-- (2026-10-15, InkShot Settings) every cue of this block plays on the Weapons bus (WeaponsVolume)"),
    ]
    h += cue_hunks(src, WEAPON_CUES, "Weapons")
    h += [
        ("-- squid and movement\n\tSquidIn",
         "-- squid and movement (2026-10-15, InkShot Settings: on the Movement bus, MovementVolume)\n\tSquidIn"),
    ]
    h += cue_hunks(src, MOVEMENT_CUES, "Movement")
    h += [
        ("-- Bus gains on top of the settings. Music sits under the effects by default (moderate).\n"
         "\tBusGains = { Master = 1, SFX = 1, UI = 0.9, Music = 0.6 },",
         "-- Bus gains on top of the settings. Music sits under the effects by default (moderate).\n"
         "\t-- (2026-10-15) Weapons / Movement = the SFX gain: at WeaponsVolume / MovementVolume 1 they equal SFX.\n"
         "\tBusGains = { Master = 1, SFX = 1, UI = 0.9, Music = 0.6, Weapons = 1, Movement = 1 },"),
        ("-- Master is the parent SoundGroup of SFX / UI / Music (Roblox multiplies nested group volumes).\n"
         "\tNestedBuses = true,",
         "-- Master is the parent SoundGroup of SFX / UI / Music / Weapons / Movement (Roblox multiplies nested\n"
         "\t-- group volumes).\n"
         "\tNestedBuses = true,\n"
         "\t-- (2026-10-15, InkShot Settings) The buses split off the effects bus, each naming the bus its cues fall\n"
         "\t-- back to while the attribute SplitBuses on StarterPlayerScripts.Client.Controllers.AudioController is\n"
         "\t-- false (the rollback: every weapon and movement sound back on SFX, as before 2026-10-15).\n"
         "\tSplitBuses = { Weapons = \"SFX\", Movement = \"SFX\" } :: { [string]: string },"),
    ]
    return h


def math_hunks(src):
    return [
        ("  busVolumes(...)           SoundGroup volumes of the Master / SFX / UI / Music buses",
         "  busVolumes(...)           SoundGroup volumes of the Master / SFX / UI / Music / Weapons / Movement buses\n"
         "\t  busFor(...)               (2026-10-15) the bus a cue plays on (Weapons / Movement -> SFX when not split)"),
        ("UiVolume: number?, -- (Chat 27B) the UI bus; nil = follow SfxVolume (the pre-27B behaviour)",
         "UiVolume: number?, -- (Chat 27B) the UI bus; nil = follow SfxVolume (the pre-27B behaviour)\n"
         "\tWeaponsVolume: number?, -- (2026-10-15) the Weapons bus, on top of SfxVolume; nil = 1\n"
         "\tMovementVolume: number?, -- (2026-10-15) the Movement bus, on top of SfxVolume; nil = 1"),
        ("export type BusGains = {\n\tMaster: number,\n\tSFX: number,\n\tUI: number,\n\tMusic: number,\n}",
         "export type BusGains = {\n\tMaster: number,\n\tSFX: number,\n\tUI: number,\n\tMusic: number,\n"
         "\tWeapons: number?, -- (2026-10-15) nil = the SFX gain\n\tMovement: number?, -- (2026-10-15) nil = the SFX gain\n}"),
        ("export type BusVolumes = {\n\tMaster: number,\n\tSFX: number,\n\tUI: number,\n\tMusic: number,\n}",
         "export type BusVolumes = {\n\tMaster: number,\n\tSFX: number,\n\tUI: number,\n\tMusic: number,\n"
         "\tWeapons: number, -- (2026-10-15)\n\tMovement: number, -- (2026-10-15)\n}"),
        ("or SfxVolume when a caller does not provide it.\n]]",
         "or SfxVolume when a caller does not provide it.\n"
         "\t(2026-10-15, InkShot Settings) Weapons / Movement = taper(SfxVolume) x taper(WeaponsVolume /\n"
         "\tMovementVolume) x their gain (nil = the SFX gain): \"Effects\" still scales every effect sound, and at the\n"
         "\tnew settings' default 1 both buses equal the SFX bus exactly (each sound as loud as it was on SFX).\n]]"),
        ("local fold = if nested then 1 else master\n",
         "local fold = if nested then 1 else master\n"
         "\tlocal sfxGain = finiteOr(gains.SFX, 1)\n"
         "\tlocal weapons = if settings.WeaponsVolume ~= nil then AudioMath.taper(settings.WeaponsVolume, exponent) else 1\n"
         "\tlocal movement = if settings.MovementVolume ~= nil then AudioMath.taper(settings.MovementVolume, exponent) else 1\n"),
        ("Music = music * finiteOr(gains.Music, 1) * fold,\n",
         "Music = music * finiteOr(gains.Music, 1) * fold,\n"
         "\t\tWeapons = sfx * weapons * finiteOr(gains.Weapons, sfxGain) * fold,\n"
         "\t\tMovement = sfx * movement * finiteOr(gains.Movement, sfxGain) * fold,\n"),
        ("-- Sound.Volume of one voice, clamped to what Roblox accepts.",
         "-- (2026-10-15) The bus a cue plays on: its own, or, when `split` is off, the bus that `fallbacks` names for it\n"
         "-- (AudioConfig.SplitBuses: Weapons / Movement -> SFX, the rollback).\n"
         "function AudioMath.busFor(bus: string, split: boolean, fallbacks: { [string]: string }?): string\n"
         "\tif split or fallbacks == nil then\n\t\treturn bus\n\tend\n\treturn fallbacks[bus] or bus\nend\n\n"
         "-- Sound.Volume of one voice, clamped to what Roblox accepts."),
    ]


def controller_hunks(src):
    return [
        ("bus follows its own UiVolume setting (Chat 27B).",
         "bus follows its own UiVolume setting (Chat 27B). (2026-10-15, InkShot Settings) The Weapons and\n"
         "\t    Movement buses (each with its own \"Glue\") carry the weapon / movement cues at SfxVolume x\n"
         "\t    WeaponsVolume / MovementVolume; the attribute SplitBuses = false on this module routes them back\n"
         "\t    to SFX (the rollback, applied live)."),
        ('"Duck", "Buses", "Instances", "VerifyCatalog" (yields;',
         '"Duck", "Buses", "Routes", "Instances", "VerifyCatalog" (yields;'),
        ("local SETTING_KEYS = { MasterVolume = true, SfxVolume = true, MusicVolume = true, UiVolume = true }",
         "local SETTING_KEYS = {\n\tMasterVolume = true,\n\tSfxVolume = true,\n\tMusicVolume = true,\n\tUiVolume = true,\n"
         "\tWeaponsVolume = true, -- (2026-10-15, InkShot Settings) the Weapons / Movement buses\n\tMovementVolume = true,\n}\n"
         "-- (2026-10-15) false on this module = every Weapons / Movement cue back on SFX (AudioConfig.SplitBuses)\n"
         "local SPLIT_ATTRIBUTE = \"SplitBuses\""),
        ("local volumes: AudioMath.VolumeSettings = { MasterVolume = 0.8, SfxVolume = 0.85, MusicVolume = 0.6, UiVolume = 0.85 }",
         "local volumes: AudioMath.VolumeSettings = {\n\tMasterVolume = 0.8,\n\tSfxVolume = 0.85,\n\tMusicVolume = 0.6,\n"
         "\tUiVolume = 0.85,\n\tWeaponsVolume = 1,\n\tMovementVolume = 1,\n}"),
        ('for _, name in { "SFX", "UI", "Music" } do',
         'for _, name in { "SFX", "UI", "Music", "Weapons", "Movement" } do'),
        ("-- Gentle glue on the effects bus so a burst of splats never clips.\n"
         "\tlocal glue = Instance.new(\"CompressorSoundEffect\")\n\tglue.Name = \"Glue\"\n\tglue.Threshold = -14\n"
         "\tglue.Ratio = 3\n\tglue.Attack = 0.01\n\tglue.Release = 0.15\n\tglue.GainMakeup = 0\n\tglue.Parent = buses.SFX",
         "-- Gentle glue on the effects bus so a burst of splats never clips. (2026-10-15) The Weapons and\n"
         "\t-- Movement buses split off it get the same glue each.\n"
         "\tfor _, name in { \"SFX\", \"Weapons\", \"Movement\" } do\n"
         "\t\tlocal glue = Instance.new(\"CompressorSoundEffect\")\n\t\tglue.Name = \"Glue\"\n\t\tglue.Threshold = -14\n"
         "\t\tglue.Ratio = 3\n\t\tglue.Attack = 0.01\n\t\tglue.Release = 0.15\n\t\tglue.GainMakeup = 0\n"
         "\t\tglue.Parent = buses[name]\n\tend"),
        ("local releaseVoice: (voice: Voice) -> ()",
         "-- (2026-10-15, InkShot Settings) The bus a cue's voices play on: Weapons / Movement, or the bus they fall\n"
         "-- back to (SFX) while this module's SplitBuses attribute is false (AudioConfig.SplitBuses).\n"
         "local function busOf(spec: CueSpec): SoundGroup?\n"
         "\tlocal split = script:GetAttribute(SPLIT_ATTRIBUTE) ~= false\n"
         "\treturn buses[AudioMath.busFor(spec.Bus, split, AudioConfig.SplitBuses)]\nend\n\n"
         "-- (2026-10-15) Moves every pooled voice to the bus busOf picks now (the SplitBuses attribute changed).\n"
         "local function rerouteVoices()\n\tfor _, voice in voicesById do\n\t\tvoice.Sound.SoundGroup = busOf(voice.Spec)\n\tend\nend\n\n"
         "local releaseVoice: (voice: Voice) -> ()"),
        ("sound.SoundGroup = buses[spec.Bus]", "sound.SoundGroup = busOf(spec)"),
        ('elseif command == "VerifyCatalog" then',
         'elseif command == "Routes" then\n'
         "\t\t\t-- (2026-10-15) cue -> the SoundGroup its voices play on now (the SplitBuses switch)\n"
         "\t\t\tlocal result = {}\n\t\t\tfor name, spec in CUES do\n\t\t\t\tlocal group = busOf(spec)\n"
         "\t\t\t\tresult[name] = if group then group.Name else \"?\"\n\t\t\tend\n\t\t\treturn result\n"
         '\t\telseif command == "VerifyCatalog" then'),
        ('maid:Add(RunService.Heartbeat:Connect(PerfProbe.Wrap("AudioController", step)))',
         "-- (2026-10-15) the SplitBuses rollback switch applies live (pooled voices move bus)\n"
         "\tmaid:Add(script:GetAttributeChangedSignal(SPLIT_ATTRIBUTE):Connect(rerouteVoices))\n"
         '\tmaid:Add(RunService.Heartbeat:Connect(PerfProbe.Wrap("AudioController", step)))'),
    ]


FILES = {
    "ReplicatedStorage.Shared.Config.AudioConfig.lua": config_hunks,
    "Client.Controllers.AudioController.AudioMath.lua": math_hunks,
    "Client.Controllers.AudioController.lua": controller_hunks,
}

for name, build in FILES.items():
    src = open(os.path.join(BEFORE, name), encoding="utf-8", newline="").read()
    hunks = build(src)
    out = src
    for old, new in hunks:
        n = out.count(old)
        if n != 1:
            sys.exit("%s: %d matches for %r" % (name, n, old[:80]))
        out = out.replace(old, new, 1)
    open(os.path.join(EXPECTED, name), "w", encoding="utf-8", newline="").write(out)
    json.dump([{"old_string": o, "new_string": n} for o, n in hunks],
              open(os.path.join(HUNKS, name + ".json"), "w", encoding="utf-8"), ensure_ascii=False)
    print("%s: %d hunks, before %d -> expected %d" % (name, len(hunks), checksum(src), checksum(out)))
