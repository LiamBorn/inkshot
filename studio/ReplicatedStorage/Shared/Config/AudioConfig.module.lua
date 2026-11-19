--!strict
--[[
	AudioConfig — the sound catalogue and mix of AudioController (Chat 19).

	INKWAVE @ 53b9aa3 synthesises every sound with WebAudio (src/audio/audio.js); Roblox cannot, so
	each INKWAVE sound name is a CUE here that plays a SAMPLE. Samples are public Roblox assets only:
	built-in content files (rbxasset://sounds/...) or free Creator Store sounds referenced by id (no
	uploads, nothing inserted into the place). Every sample records its asset name and creator; every
	id was verified to load in Studio (Sound.IsLoaded, TimeLength > 0; see handoffs/19-audio-fx.md).

	Cue fields (INKWAVE def values unless noted): Gain = voice level, Max = voices of the cue at once
	(the oldest is stolen), Jitter = random +- pitch, MinGap = the same cue within this window collapses
	into one (also the caller-side rate limits of main.js, e.g. hit marker 0.06 s, hurt 0.25 s),
	Pitch = base PlaybackSpeed, Bus = SFX | UI | Music | Weapons | Movement, Loop = only through StartLoop,
	RollOffMax = audible distance (studs) of positional plays.

	Volumes: Sound.Volume = Gain x sample Volume x call volume x OutputGain; the bus SoundGroups apply
	the player's MasterVolume / SfxVolume / MusicVolume settings through the INKWAVE taper (v^1.5).
	(2026-10-15, InkShot Settings) Weapon cues play on the Weapons bus and movement cues on the Movement bus:
	their volume is SfxVolume ("Effects") x WeaponsVolume / MovementVolume, so at those settings' default 1
	they sound exactly as they did on SFX. AudioController's SplitBuses attribute = false routes them back to
	SFX (the rollback; SplitBuses below).
	Sample Volume normalises the loudness of each sample (measured in Studio, see the handoff).
	Owner: Chat 19.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

export type BusName = "SFX" | "UI" | "Music" | "Weapons" | "Movement"

export type SampleSpec = {
	Id: string, -- "rbxassetid://<id>" or "rbxasset://sounds/<file>"
	Name: string, -- asset name as published
	Creator: string, -- creator name as published
	Volume: number, -- loudness normalisation (x Sound.Volume)
	Start: number?, -- playback region start (seconds), trims leading silence / picks one hit
	Length: number?, -- playback region length (seconds)
}

export type CueSpec = {
	Sample: string,
	Bus: BusName,
	Gain: number,
	Max: number,
	Jitter: number,
	MinGap: number?,
	Pitch: number?,
	Loop: boolean?,
	RollOffMin: number?,
	RollOffMax: number?,
}

local function cue(
	sample: string,
	bus: BusName,
	gain: number,
	max: number,
	jitter: number,
	minGap: number?,
	pitch: number?
): CueSpec
	return { Sample = sample, Bus = bus, Gain = gain, Max = max, Jitter = jitter, MinGap = minGap, Pitch = pitch }
end

local function loop(sample: string, bus: BusName, gain: number, max: number, pitch: number?): CueSpec
	return { Sample = sample, Bus = bus, Gain = gain, Max = max, Jitter = 0, Pitch = pitch, Loop = true }
end

local PSE = "ProSoundEffects" -- Pro Sound Effects library (public, free; "Courtesy of Pro Sound Effects")
local APM = "APMOfficial" -- APM Music (public, free)
local ROBLOX = "Roblox" -- classic Roblox sounds (public)
local BUILTIN = "Roblox (built-in content)"
local DAILY = "DailySoundsFX" -- Daily Sounds free game sounds (public, free; synthesized, no samples)
-- (2026-11-03, FPS template port) Roblox's official "Templates" account: the FPS System template's blaster sounds
local TEMPLATES = "Templates"

local function sample(id: number | string, name: string, creator: string, volume: number, start: number?, length: number?): SampleSpec
	local content = if type(id) == "number" then "rbxassetid://" .. tostring(id) else id
	return { Id = content, Name = name, Creator = creator, Volume = volume, Start = start, Length = length }
end

--[[
	Samples. Volume = normalisation from a silent AudioAnalyzer measurement in Studio (one-shots to a
	0.25 RMS peak, loops to 0.1 RMS, music to 0.12 RMS); Start / Length trim leading silence or long
	tails. Candidates rejected by the same measurement: bright hissy sprays (8 kHz+ centroid) for the
	rapid-fire shot, tonal "ting"/whistle/coin sounds (high narrow-band peaks) for frequent cues, and
	every electronic ping (the classic electronicpingshort.wav is banned outright).
]]
-- stylua: ignore
local SAMPLES: { [string]: SampleSpec } = {
	-- weapons
	Squirt       = sample(9117842018, "Pop Airy 8 (SFX)", PSE, 1.57),
	BlasterShot  = sample(9119669160, "Suction Pop 6 (SFX)", PSE, 0.36),
	Pump         = sample(9120893534, "Wood Hits Wood Lodge Pole 7 (SFX)", PSE, 1.09),
	Explosion    = sample(9114520162, "Food Valley 13 (SFX)", PSE, 1.03),
	ChargerShot  = sample(9120563177, "Water Hose Gun 1 (SFX)", PSE, 1.3),
	Charge       = sample(9120348216, "Underwater Movement 901 (SFX)", PSE, 4, 0.36, 2.5),
	Chime        = sample(9116423788, "Magic Transformation 35 (SFX)", PSE, 2.45),
	Whoosh       = sample(9119739860, "Swoosh Pack High End Multiple Variations 11 (SFX)", PSE, 3.4),
	Roll         = sample(9119184692, "Skateboard Slow Start Rolling Wheels 1 (SFX)", PSE, 1.14, 3, 8),
	DryClick     = sample(12221976, "clickfast.wav", ROBLOX, 1.06),
	-- (2026-11-03, FPS template port) the FPS System template's blaster sounds (its AudioPlayers are kept in
	-- ReplicatedStorage.FPSViewModels.Sounds); every id loaded in Studio (ContentProvider Success) on 2026-11-03
	TplBlasterEquip  = sample(17682721729, "FPS System template: Blaster Equip", TEMPLATES, 1),
	TplBlasterMagOut = sample(17682718926, "FPS System template: Blaster MagOut", TEMPLATES, 1),
	TplBlasterMagIn  = sample(17682720424, "FPS System template: Blaster MagIn", TEMPLATES, 1),
	TplBlasterShot1  = sample(17682716783, "FPS System template: Blaster Shoot1", TEMPLATES, 1),
	TplBlasterShot2  = sample(17682717634, "FPS System template: Blaster Shoot2", TEMPLATES, 1),
	TplBlasterShot3  = sample(17682717390, "FPS System template: Blaster Shoot3", TEMPLATES, 1),
	TplAutoEquip     = sample(17682721374, "FPS System template: AutoBlaster Equip", TEMPLATES, 1),
	TplAutoMagOut    = sample(17682717977, "FPS System template: AutoBlaster MagOut", TEMPLATES, 1),
	TplAutoMagIn     = sample(17682720701, "FPS System template: AutoBlaster MagIn", TEMPLATES, 1),
	TplAutoCharger   = sample(17682723174, "FPS System template: AutoBlaster Charger", TEMPLATES, 1),
	TplAutoShot1     = sample(17682714653, "FPS System template: AutoBlaster Shoot1", TEMPLATES, 1),
	TplAutoShot2     = sample(17682715119, "FPS System template: AutoBlaster Shoot2", TEMPLATES, 1),
	TplAutoShot3     = sample(17682727512, "FPS System template: AutoBlaster Shoot3", TEMPLATES, 1),
	-- paint and bodies
	Splat        = sample(12222152, "splat.wav", ROBLOX, 0.63),
	WetSlap      = sample(9120644065, "Wet Impacts 6 (SFX)", PSE, 1.03),
	SplatBig     = sample(9113663393, "Cake Wet Splats 2 (SFX)", PSE, 1.89),
	Squish       = sample(9120644322, "Wet Impacts 9 (SFX)", PSE, 1.1),
	Drip         = sample(9125617163, "Kitchen Sink Drips Metal Sink Drops Leak Fau (SFX)", PSE, 4),
	-- bombs and specials
	Tick         = sample(9119978034, "Temple Blocks Impact Some Double Hits 19 (SFX)", PSE, 1.75),
	PowerUp      = sample(9120733724, "Whoosh Rising Swish Airy Various Pitches 2 (SFX)", PSE, 1.77),
	Slam         = sample(9114036511, "Deep Impacts 7 (SFX)", PSE, 0.36),
	Rain         = sample(9112875878, "Splatty Rain 1 (SFX)", PSE, 4),
	Thunder      = sample(12222030, "HalloweenThunder.wav", ROBLOX, 0.84),
	Launch       = sample(9120733055, "Whoosh Rising Swish Airy Various Pitches 1 (SFX)", PSE, 1.02),
	-- squid and movement
	Dive         = sample(12222054, "Kerplunk.wav", ROBLOX, 1.24),
	PopOut       = sample(9117183939, "Pacifier 4 (SFX)", PSE, 0.93),
	Splash       = sample("rbxasset://sounds/impact_water.mp3", "impact_water.mp3", BUILTIN, 0.83, 0, 1),
	SwimLoop     = sample(9120348233, "Underwater Movement 1001 (SFX)", PSE, 3.7, 0.2, 4),
	Jump         = sample(9119669380, "Suction Pop 4 (SFX)", PSE, 1.68),
	Land         = sample(9114523612, "Foot Stomp 6 (SFX)", PSE, 2.14),
	StepDry      = sample(9114523629, "Foot Stomp 7 (SFX)", PSE, 3.2),
	StepWet      = sample(9125565954, "Foot Bump Tub Barefoot Hits Smacks Against W (SFX)", PSE, 3.6),
	Sizzle       = sample(9120667697, "Whip Cream 1 (SFX)", PSE, 1.92, 0.2, 8),
	-- combat feedback
	HitTick      = sample(9117373573, "Ping Pong Ball Bouncing On Wood Paddle 3 (SFX)", PSE, 2.29),
	Immune       = sample(9119072899, "Shield Impacts 2 (SFX)", PSE, 0.99),
	Hurt         = sample(9117283124, "Penguins Flop Watery Splatting Impacts 2 (SFX)", PSE, 1.13),
	KillConfirm  = sample(9113263454, "Balloon Pop 1 (SFX)", PSE, 0.49),
	Splatted     = sample(9113469902, "Body Fall Gooshy Mud 1 (SFX)", PSE, 0.57, 0.15),
	AllyDown     = sample(9125337823, "Bubbles Big Deep Bloop Swells Slow Pass Bys  (SFX)", PSE, 0.92, 0.2, 1.4),
	LowInk       = sample(9113537815, "Boink Wet Suction Pop Blip Hollow 3 (SFX)", PSE, 0.7),
	Refill       = sample(9120346015, "Underwater Movement 101 (SFX)", PSE, 2.66, 0.15),
	Sparkle      = sample(9116421827, "Magic Transformation 10 (SFX)", PSE, 1.13),
	Respawn      = sample(9116423056, "Magic Transformation 26 (SFX)", PSE, 2.53),
	-- match flow
	Ready        = sample(1841186421, "Round One (a)", APM, 0.61),
	Go           = sample(9038917219, "Up For Anything - Hit1", APM, 0.75, 0, 3),
	Alert        = sample(9038917439, "Up For Anything - Hit4", APM, 0.81),
	TimesUpSting = sample(9040468261, "Hitch A Different Ride - Tag4", APM, 0.66, 0, 3.5),
	Drumroll     = sample(1842251033, "Snare Drum Roll", APM, 1.16, 0.35, 2.7),
	Cymbal       = sample(1842279633, "Hand Cymbal Sounds (a)", APM, 1.22, 0, 2.5),
	Victory      = sample(9038916885, "Up For Anything - Tag3", APM, 0.78),
	Defeat       = sample(9040173087, "Playful Little Memories (sting a)", APM, 1.71),
	Coin         = sample(9117374232, "Ping Pong Ball Bouncing On Wood Paddle 10 (SFX)", PSE, 3.52),
	-- (2026-10-08, user request: "make the coin pickup play a sound") a bright 0.5 s coin pickup for the coin
	-- drop's pickups; measured silently in Studio (AudioPlayer -> AudioAnalyzer): RMS peak 0.58 -> 0.25, onset
	-- 17 ms. Roblox's CoinTransfer_01 (127645268874265) was the other candidate: a 1.66 s jingle, too long
	CoinPickup   = sample(130378474223829, "Coin Pickup - Daily Sounds", DAILY, 0.43),
	LevelUp      = sample(1839881844, "Spinning Around (b)", APM, 0.56, 0, 3),
	-- menus
	UiClick      = sample(9119981083, "Temple Blocks Impact Some Double Hits 12 (SFX)", PSE, 1.39),
	UiConfirm    = sample(9119977025, "Temple Blocks Impact Some Double Hits 2 (SFX)", PSE, 1.45),
	UiBack       = sample(9120274697, "Tube Donk Hollow Hits 4 (SFX)", PSE, 0.65),
	UiError      = sample(9120785778, "Wobble Board 6 (SFX)", PSE, 0.77),
	-- music (looped)
	MusicBattle  = sample(9038916424, "Up For Anything - Alt4, Lite", APM, 1.35),
	MusicFinal   = sample(9046104193, "Recre Rock", APM, 0.89),
}

-- stylua: ignore
local CUES: { [string]: CueSpec } = {
	-- weapons (Chat 07 / 12 call these for local shots; remote shots come from ShotFired)
	-- (2026-10-15, InkShot Settings) every cue of this block plays on the Weapons bus (WeaponsVolume)
	ShootShooter   = cue("Squirt",      "Weapons", 0.72, 8, 0.05, 0.02),
	ShootDualies   = cue("Squirt",      "Weapons", 0.8, 10, 0.04, 0.018, 1.12),
	ShootSplatling = cue("Squirt",      "Weapons", 0.6, 10, 0.05, 0.03, 1.2),
	ShootBlaster   = cue("BlasterShot", "Weapons", 0.55, 4, 0.04),
	BlasterPump    = cue("Pump",        "Weapons", 0.62, 3, 0.03),
	BlasterBoom    = cue("Explosion",   "Weapons", 0.55, 4, 0.05, nil, 1.15),
	-- Ivory arsenal (2026-10-03): Ink Shotgun, Ink Burst Rifle, Ink RPG (FeedbackMap Sound families)
	ShootShotgun   = cue("BlasterShot", "Weapons", 0.75, 4, 0.04, nil, 0.8),
	ShootBurst     = cue("Squirt",      "Weapons", 0.78, 10, 0.04, 0.02, 0.88),
	ShootRocket    = cue("Launch",      "Weapons", 0.7, 3, 0.04, nil, 1.3),
	RocketBoom     = cue("Explosion",   "Weapons", 0.85, 4, 0.05, nil, 0.78),
	ShootPistol    = cue("BlasterShot", "Weapons", 0.62, 6, 0.04, 0.03, 1.4),
	ShootCharger   = cue("ChargerShot", "Weapons", 0.55, 4, 0.03),
	ChargerCharge  = loop("Charge",     "Weapons", 0.28, 2),
	ChargerFull    = cue("Chime",       "Weapons", 0.24, 2, 0),
	RollerFlick    = cue("Whoosh",      "Weapons", 0.6, 3, 0.05),
	RollLoop       = loop("Roll",       "Weapons", 0.24, 2),
	DodgeRoll      = cue("Whoosh",      "Weapons", 0.55, 3, 0.05, nil, 0.85),
	SloshThrow     = cue("Whoosh",      "Weapons", 0.6, 3, 0.05, nil, 0.75),
	SloshLand      = cue("SplatBig",    "Weapons", 0.58, 4, 0.06, 0.05),
	SplatlingSpin  = loop("Charge",     "Weapons", 0.21, 3, 0.8),
	SplatlingReady = cue("Chime",       "Weapons", 0.3, 2, 0, nil, 0.85),
	SplatlingWind  = cue("Whoosh",      "Weapons", 0.34, 2, 0.03, nil, 0.7),
	EmptyClick     = cue("DryClick",    "Weapons", 0.6, 2, 0.03, 0.08),
	-- wave H (Chat 32): slots and magazines (WeaponController plays them 2D for the local player; the
	-- reload pitch follows each gun's reload time). Existing verified samples only.
	WeaponSwitch   = cue("Pump",        "Weapons", 0.42, 2, 0.03, 0.05, 1.45),
	ReloadStart    = cue("Pump",        "Weapons", 0.5, 2, 0.03, 0.05, 1.12),
	ReloadEnd      = cue("DryClick",    "Weapons", 0.72, 2, 0.02, 0.05, 0.75),
	-- (2026-11-03, FPS template port) the first-person rigs' animation markers (CharacterVisualController FpsViewModel:
	-- "Fps" .. rig .. marker); gains = the template's AudioPlayer volumes. The Shoot cues play only with ShotSounds on.
	FpsBlasterEquip      = cue("TplBlasterEquip",  "Weapons", 0.25, 2, 0.02, 0.05),
	FpsBlasterMagOut     = cue("TplBlasterMagOut", "Weapons", 0.5, 2, 0.02, 0.05),
	FpsBlasterMagIn      = cue("TplBlasterMagIn",  "Weapons", 0.5, 2, 0.02, 0.05),
	FpsBlasterShoot1     = cue("TplBlasterShot1",  "Weapons", 0.5, 3, 0.02),
	FpsBlasterShoot2     = cue("TplBlasterShot2",  "Weapons", 0.5, 3, 0.02),
	FpsBlasterShoot3     = cue("TplBlasterShot3",  "Weapons", 0.5, 3, 0.02),
	FpsAutoBlasterEquip  = cue("TplAutoEquip",     "Weapons", 0.25, 2, 0.02, 0.05),
	FpsAutoBlasterMagOut = cue("TplAutoMagOut",    "Weapons", 0.5, 2, 0.02, 0.05),
	FpsAutoBlasterMagIn  = cue("TplAutoMagIn",     "Weapons", 0.5, 2, 0.02, 0.05),
	FpsAutoBlasterCharger = cue("TplAutoCharger",  "Weapons", 0.5, 2, 0.02, 0.05),
	FpsAutoBlasterShoot1 = cue("TplAutoShot1",     "Weapons", 0.5, 3, 0.02),
	FpsAutoBlasterShoot2 = cue("TplAutoShot2",     "Weapons", 0.5, 3, 0.02),
	FpsAutoBlasterShoot3 = cue("TplAutoShot3",     "Weapons", 0.5, 3, 0.02),

	-- paint and bodies
	SplatSmall     = cue("Splat",       "SFX", 0.42, 8, 0.07, 0.03),
	SplatBig       = cue("SplatBig",    "SFX", 0.55, 4, 0.06),
	InkHitWall     = cue("WetSlap",     "SFX", 0.6, 6, 0.07, 0.03),
	InkHitBody     = cue("Squish",      "SFX", 0.5, 5, 0.07, 0.03),
	InkDrip        = cue("Drip",        "SFX", 0.18, 4, 0.12, 0.04),

	-- bombs and specials (Chat 11)
	BombThrow      = cue("Whoosh",      "SFX", 0.7, 3, 0.05, nil, 1.1),
	BombBeep       = cue("Tick",        "SFX", 0.2, 3, 0, 0.05, 1.3),
	BombExplode    = cue("Explosion",   "SFX", 0.6, 3, 0.05),
	SpecialActivate = cue("PowerUp",    "SFX", 0.45, 2, 0),
	SpecialSlam    = cue("Slam",        "SFX", 0.48, 2, 0.03),
	StormRain      = loop("Rain",       "SFX", 0.22, 2),
	StormThunder   = cue("Thunder",     "SFX", 0.6, 2, 0.05),
	SuperJump      = cue("Launch",      "SFX", 0.42, 2, 0.03),
	SuperJumpLand  = cue("SplatBig",    "SFX", 0.5, 2, 0.04, nil, 0.85),

	-- squid and movement (2026-10-15, InkShot Settings: on the Movement bus, MovementVolume)
	SquidIn        = cue("Dive",        "Movement", 0.4, 3, 0.06),
	SquidOut       = cue("PopOut",      "Movement", 0.48, 3, 0.06),
	SwimSplash     = cue("Splash",      "Movement", 0.8, 3, 0.06, 0.15), -- 0.15 s: dives / emerges flicker on mixed ink
	SwimLoop       = loop("SwimLoop",   "Movement", 0.18, 2),
	ClimbLoop      = loop("SwimLoop",   "Movement", 0.16, 2, 1.1),
	Jump           = cue("Jump",        "Movement", 0.48, 3, 0.05),
	Land           = cue("Land",        "Movement", 0.4, 3, 0.06),
	StepDry        = cue("StepDry",     "Movement", 0.16, 6, 0.08, 0.05),
	StepInk        = cue("StepWet",     "Movement", 0.2, 6, 0.08, 0.05),
	StepEnemy      = cue("StepWet",     "Movement", 0.2, 6, 0.06, 0.06, 0.85),
	EnemyInkSizzle = loop("Sizzle",     "Movement", 0.26, 2),

	-- combat feedback (interface: never positional)
	HitMarker      = cue("HitTick",     "UI", 0.48, 4, 0, 0.06),
	Headshot       = cue("HitTick",     "UI", 0.66, 4, 0, 0.06, 1.55), -- wave H (Chat 32): a Head zone hit
	HitImmune      = cue("Immune",      "UI", 0.4, 2, 0, 0.06),
	Hurt           = cue("Hurt",        "SFX", 0.5, 3, 0.06, 0.25),
	SplatEnemy     = cue("KillConfirm", "UI", 0.45, 3, 0),
	SplattedSelf   = cue("Splatted",    "UI", 0.55, 1, 0),
	AllySplatted   = cue("AllyDown",    "UI", 0.34, 2, 0),
	LowInk         = cue("LowInk",      "UI", 0.38, 1, 0, 0.4),
	RefillFull     = cue("Refill",      "UI", 0.26, 1, 0),
	SpecialReady   = cue("Sparkle",     "UI", 0.35, 1, 0),
	Respawn        = cue("Respawn",     "UI", 0.35, 2, 0),

	-- match flow
	Ready          = cue("Ready",       "UI", 0.4, 1, 0),
	GoHorn         = cue("Go",          "UI", 0.5, 1, 0),
	CountdownTick  = cue("Tick",        "UI", 0.3, 2, 0, 0.2),
	FinalCount     = cue("Tick",        "UI", 0.38, 2, 0, 0.2, 1.1),
	OneMinute      = cue("Alert",       "UI", 0.36, 1, 0),
	Overtime       = cue("Alert",       "UI", 0.36, 1, 0, nil, 0.9),
	TimesUp        = cue("TimesUpSting", "UI", 0.27, 1, 0),
	JudgeDrumroll  = cue("Drumroll",    "UI", 0.42, 1, 0),
	JudgeReveal    = cue("Cymbal",      "UI", 0.5, 1, 0),
	Victory        = cue("Victory",     "UI", 0.28, 1, 0),
	Defeat         = cue("Defeat",      "UI", 0.3, 1, 0),
	DrawJingle     = cue("Cymbal",      "UI", 0.3, 1, 0, nil, 0.85),
	-- (match end build, 2026-10-09) the round-end show (MatchHud/RoundEnd plays them on its clock)
	MvpReveal      = cue("Cymbal",      "UI", 0.42, 1, 0, nil, 1.12),
	LineupPop      = cue("Chime",       "UI", 0.26, 5, 0.03, 0.04),
	-- mode banners (Chat 15: Notify Kind "Banner", Data.Id)
	FlagTaken      = cue("Alert",       "UI", 0.34, 1, 0, nil, 1.1),
	FlagDropped    = cue("Tick",        "UI", 0.35, 1, 0, nil, 0.8),
	FlagReturned   = cue("Chime",       "UI", 0.3, 1, 0),
	FlagCaptured   = cue("Cymbal",      "UI", 0.45, 1, 0),
	XpTick         = cue("Coin",        "UI", 0.4, 4, 0.01, 0.03),
	-- (2026-10-08) a coin of the coin drop reaching the player (FXController; FXConfig.CoinDrop.Sound: pitch
	-- rising along a quick run of pickups)
	CoinPickup     = cue("CoinPickup",  "UI", 0.5, 6, 0.02, 0.03),
	LevelUp        = cue("LevelUp",     "UI", 0.4, 1, 0),

	-- menus (Chat 14 / 27 call these)
	UiHover        = cue("UiClick",     "UI", 0.14, 3, 0.02, 0.03, 1.2),
	UiClick        = cue("UiClick",     "UI", 0.26, 3, 0.03),
	UiConfirm      = cue("UiConfirm",   "UI", 0.2, 2, 0),
	UiBack         = cue("UiBack",      "UI", 0.19, 2, 0),
	UiToggle       = cue("UiClick",     "UI", 0.32, 2, 0.02, nil, 0.9),
	UiSlider       = cue("UiClick",     "UI", 0.22, 3, 0, 0.025, 1.3),
	UiError        = cue("UiError",     "UI", 0.13, 2, 0),
	-- wave H UI kit (Chat 30: Client/UI UiFx, InkSplatter, UiScreens); existing verified samples only
	UiDrip         = cue("Drip",        "UI", 0.24, 3, 0.1, 0.05),
	UiOpen         = cue("Whoosh",      "UI", 0.16, 2, 0.03, 0.05, 1.35),
	UiClose        = cue("Whoosh",      "UI", 0.13, 2, 0.03, 0.05, 1.1),
	UiSplatIn      = cue("SplatBig",    "UI", 0.5, 2, 0.04),
	UiSplatClear   = cue("Splash",      "UI", 0.34, 2, 0.04, nil, 1.15),
	UiVoteTick     = cue("Tick",        "UI", 0.24, 2, 0, 0.08, 1.2),
	UiVoteLock     = cue("UiConfirm",   "UI", 0.3, 1, 0, nil, 0.9),

	-- music (looped tracks on the Music bus; MusicDirector picks them by match phase)
	MusicBattle    = loop("MusicBattle", "Music", 1, 1),
	MusicFinal     = loop("MusicFinal",  "Music", 1, 1),
	-- (Chat 39) the wave H lobby (not deployed): its own calm state — the battle sample's "Lite" mix,
	-- softer and a little slower, independent of the running round; swap the sample here when a
	-- dedicated lobby track is chosen (owner decision)
	MusicLobby     = loop("MusicBattle", "Music", 0.5, 1, 0.92),
}

return Immutable.deepFreeze({
	Version = 1,

	-- Perceptual taper of the volume settings (INKWAVE taper(v) = v^1.5).
	TaperExponent = 1.5,
	-- Bus gains on top of the settings. Music sits under the effects by default (moderate).
	-- (2026-10-15) Weapons / Movement = the SFX gain: at WeaponsVolume / MovementVolume 1 they equal SFX.
	BusGains = { Master = 1, SFX = 1, UI = 0.9, Music = 0.6, Weapons = 1, Movement = 1 },
	-- Master is the parent SoundGroup of SFX / UI / Music / Weapons / Movement (Roblox multiplies nested
	-- group volumes).
	NestedBuses = true,
	-- (2026-10-15, InkShot Settings) The buses split off the effects bus, each naming the bus its cues fall
	-- back to while the attribute SplitBuses on StarterPlayerScripts.Client.Controllers.AudioController is
	-- false (the rollback: every weapon and movement sound back on SFX, as before 2026-10-15).
	SplitBuses = { Weapons = "SFX", Movement = "SFX" } :: { [string]: string },
	-- Global make-up gain so INKWAVE's voice gains land at Roblox listening levels.
	OutputGain = 1.6,

	MaxVoices = 48, -- one-shots at once (INKWAVE MAX_VOICES)
	MaxLoops = 24, -- loops at once (INKWAVE MAX_LOOPS)
	DefaultMax = 6,
	DefaultMinGap = 0.018, -- INKWAVE AudioEngine.play merge window
	UnknownLength = 3, -- seconds a voice is kept when its sample length is not known yet
	LoopFadeIn = 0.06,
	LoopFadeOut = 0.15,
	MusicFade = 1.2,
	MusicStopFade = 0.4, -- INKWAVE main.js:495 (time's up)

	-- 3D roll-off (INKWAVE panner: inverse, refDistance 3 m, maxDistance 60 m at 4 studs/m).
	RollOff = { Min = 12, Max = 240 },

	-- Music duck (INKWAVE AudioEngine.duck: attack 0.08 s, release 0.6 s).
	Duck = { Attack = 0.08, Release = 0.6 },

	-- (Chat 43) The results stingers (JudgeDrumroll, JudgeReveal, Victory / Defeat / DrawJingle, XpTick,
	-- LevelUp) are timed by the HUD's round-end timeline (UIController MatchHud/Models/ResultsTimeline: the
	-- drumroll at 0.8 s, the reveal at the drumroll sample's end = 0.8 + Samples.Drumroll.Length - 0.05,
	-- the jingle when the results board opens) and played from the frames that show those beats.

	Samples = SAMPLES,
	Cues = CUES,

	-- INKWAVE audio.js names accepted as aliases of the cues above, so code written against INKWAVE's
	-- catalogue (e.g. MapController's "ui_hover", "super_jump") plays the same sounds and shares their
	-- voice caps and merge windows.
	Aliases = {
		ui_hover = "UiHover", ui_click = "UiClick", ui_confirm = "UiConfirm", ui_back = "UiBack",
		ui_toggle = "UiToggle", ui_slider = "UiSlider", ui_error = "UiError",
		shoot_shooter = "ShootShooter", shoot_blaster = "ShootBlaster", blaster_pump = "BlasterPump",
		blaster_boom = "BlasterBoom", charger_charge = "ChargerCharge", charger_full = "ChargerFull",
		shoot_charger = "ShootCharger", roller_flick = "RollerFlick", roll = "RollLoop",
		shoot_dualies = "ShootDualies", dualies_roll = "DodgeRoll", slosh_throw = "SloshThrow",
		slosh_land = "SloshLand", splatling_spin = "SplatlingSpin", splatling_ready = "SplatlingReady",
		shoot_splatling = "ShootSplatling", splatling_wind = "SplatlingWind",
		splat_small = "SplatSmall", splat_big = "SplatBig", ink_hit_wall = "InkHitWall",
		bomb_throw = "BombThrow", bomb_beep = "BombBeep", bomb_explode = "BombExplode",
		squid_in = "SquidIn", squid_out = "SquidOut", swim = "SwimLoop", climb = "ClimbLoop",
		swim_splash = "SwimSplash", jump = "Jump", land = "Land",
		hit_marker = "HitMarker", ink_hit_body = "InkHitBody", hurt = "Hurt", splat_enemy = "SplatEnemy",
		splatted_self = "SplattedSelf", ally_splatted = "AllySplatted", enemy_ink_sizzle = "EnemyInkSizzle",
		low_ink = "LowInk", empty_click = "EmptyClick", refill_full = "RefillFull",
		special_ready = "SpecialReady", special_activate = "SpecialActivate", special_slam = "SpecialSlam",
		storm_rain = "StormRain", storm_thunder = "StormThunder", respawn = "Respawn",
		super_jump = "SuperJump", super_jump_land = "SuperJumpLand",
		ready = "Ready", go_horn = "GoHorn", countdown_tick = "CountdownTick", final_count = "FinalCount",
		one_minute = "OneMinute", times_up = "TimesUp", judge_drumroll = "JudgeDrumroll",
		judge_reveal = "JudgeReveal", victory_fanfare = "Victory", defeat_jingle = "Defeat",
		xp_tick = "XpTick", level_up = "LevelUp", step_dry = "StepDry", step_ink = "StepInk",
		step_enemy = "StepEnemy", ink_drip = "InkDrip",
	} :: { [string]: string },
})
