"""
InkShot gameplay SFX catalogue (2026-10-30): every sound moment of the WIP place, with the ElevenLabs prompt that
makes its sound. `python3 catalog.py` writes catalog.json (read by tools/generate.py, tools/storyboard.py and the plan).

Status
  Replace  the cue exists and plays today (AudioConfig.Cues); only its sample changes
  Wire     the cue exists in AudioConfig but nothing plays it yet; needs a one-line call
  New      a new cue plus a code hook (named in `hook`)
  Keep     the user picked the current sound earlier; the new one is only offered as an alternative

Source of the cue list: the 10-29 live dump (reference/final_gameplay_hud/build/cleanup/dump/live1029/src),
ReplicatedStorage.Shared.Config.AudioConfig + FXController.FeedbackMap + AudioController.AudioCues.
"""

import json
import os

# One look for the whole set, appended to every prompt (STINGER for the musical stingers, which may have a tune).
STYLE = ("stylized cartoon arcade shooter game sound effect, gooey liquid ink world, punchy and clean, "
         "tight and dry, no music, no voice, no speech")
STINGER = "short video game stinger, playful bright cartoon style, polished mix, no voice, no speech"
UI = "clean modern mobile game UI sound, crisp, very short, no music, no voice"

CATEGORIES = [
    ("guns", "1. Guns: shots, handling, melee"),
    ("trails", "2. Shot trails and impacts"),
    ("abilities", "3. Abilities: grenade, specials, slide, emotes"),
    ("movement", "4. Squid form and movement"),
    ("teleport", "5. Super Jump to a teammate and server teleports"),
    ("spectate", "6. Spectating (death cam, admin spectate)"),
    ("combat", "7. Combat feedback and HUD call-outs"),
    ("match", "8. Match flow and results"),
    ("ui", "9. Menus and HUD interface"),
    ("lobby", "10. Lobby, store, crates and rewards"),
]

ENTRIES = []


def S(id, cat, status, dur, moment, hook, prompt, variants=1, loop=False, infl=0.55, style=STYLE, bus="SFX",
      who="", note=""):
    ENTRIES.append({
        "id": id, "cat": cat, "status": status, "dur": dur, "moment": moment, "hook": hook,
        "prompt": prompt + (", " + style if style else ""), "variants": variants, "loop": loop,
        "influence": infl, "bus": bus, "who": who, "note": note,
    })


# ---------------------------------------------------------------------------------------------------------- guns
G = "guns"
S("ShootShooter", G, "Replace", 0.5, "Ink AK fires a round (full auto, 10 a second)",
  "FeedbackMap.shotCues default (Shooter archetype)",
  "single shot of a toy-like compressed-air ink rifle, tight punchy 'thwip-pap' with a short wet splat of thick paint "
  "at the end, sharp transient, very short tail", variants=3, bus="Weapons", who="shooter 2D, others 3D")
S("ShootBurst", G, "Replace", 0.5, "Ink Burst Rifle fires one round of its 3-round burst",
  "FeedbackMap.shotCues BurstRifle",
  "single crisp shot of a precise ink burst rifle, higher and sharper than an assault rifle, metallic click with a "
  "quick wet spit, very short", variants=2, bus="Weapons", who="shooter 2D, others 3D")
S("ShootShotgun", G, "Replace", 0.9, "Ink Shotgun blast",
  "FeedbackMap.shotCues Shotgun (layer 1)",
  "deep boomy blast of an ink shotgun firing many paint pellets at once, wet whump with a spray of splatter",
  bus="Weapons", who="shooter 2D, others 3D")
S("BlasterPump", G, "Replace", 0.6, "Ink Shotgun pump-action rack 0.3 s after each blast",
  "FeedbackMap.shotCues Shotgun (layer 2, delay 0.3 s)",
  "pump-action rack of a chunky plastic ink shotgun, two firm clacks 'chk-chk' with a little liquid slosh",
  bus="Weapons")
S("ShootCharger", G, "Replace", 1.2, "Ink Sniper fires (pitch drops with the charge)",
  "FeedbackMap.shotCues Charger",
  "powerful ink sniper shot, sharp high-pressure crack followed by a thin whoosh of an ink beam streaking away, "
  "wet tail", bus="Weapons", who="shooter 2D, others 3D")
S("ChargerCharge", G, "Replace", 2.0, "Ink Sniper charging (held right trigger), loops until the shot",
  "Charger archetype StartLoop",
  "steady pressurized charging whine of an ink tank building up pressure, smooth bubbling hum, seamless loop",
  loop=True, bus="Weapons")
S("ChargerFull", G, "Replace", 0.6, "Ink Sniper reaches full charge",
  "Charger archetype PlayCue",
  "bright glassy 'ting' with a tiny liquid bubble pop, fully charged ready cue", bus="Weapons")
S("SniperBolt", G, "New", 0.5, "Ink Sniper bolt cycle after a shot (the 0.35 s bolt cooldown)",
  "FeedbackMap.shotCues Charger: add { Cue = 'SniperBolt', Delay = 0.22 }",
  "mechanical bolt-action rack of a plastic ink sniper rifle, quick clack-clack with a little liquid slosh",
  bus="Weapons")
S("ShootPistol", G, "Replace", 0.5, "Ink Pistol shot (Gun Game)",
  "FeedbackMap.shotCues Pistol",
  "light snappy ink pistol pop, small and quick, wet tick at the end", variants=2, bus="Weapons")
S("ShootRocket", G, "Replace", 1.0, "Ink RPG launch (Gun Game)",
  "FeedbackMap.shotCues Rocket (layer 1)",
  "cartoon ink rocket launch, hollow 'thoomp' followed by a hissing ignition whoosh", bus="Weapons")
S("ShootBlaster", G, "Replace", 0.6, "Blaster pop: the RPG's second launch layer (and Blaster guns)",
  "FeedbackMap.shotCues Rocket layer 2 / Blaster",
  "chunky blaster pop, fat compressed thump launching a big glob of ink", bus="Weapons")
S("RocketBoom", G, "Replace", 1.6, "Ink RPG rocket explodes",
  "WeaponController / Blaster archetype",
  "big gooey ink explosion, deep boom with a wet splattering burst and droplets raining down, no fire crackle",
  bus="Weapons", who="3D, everyone near")
S("BlasterBoom", G, "Replace", 0.9, "Blaster glob bursts in mid-air",
  "Blaster archetype",
  "medium ink ball bursting in mid-air, wet pop with a splatter", bus="Weapons")
S("RollerFlick", G, "Replace", 0.8, "Swell Roller flick (Gun Game)",
  "FeedbackMap.shotCues Roller Flick",
  "heavy wet fling of paint off a big paint roller, whooshing splash", bus="Weapons")
S("RollLoop", G, "Replace", 2.0, "Swell Roller rolling on the ground (Gun Game)",
  "Roller archetype StartLoop",
  "big paint roller rolling over the ground, sticky wet squelchy rolling, seamless loop", loop=True, bus="Weapons")
S("SloshThrow", G, "Replace", 0.8, "Tidebucket Slosher throw (Gun Game)",
  "FeedbackMap.shotCues Slosher",
  "a bucket of thick ink thrown forward in one big slosh, wet whoosh", bus="Weapons")
S("SloshLand", G, "Replace", 0.7, "Slosher wave lands",
  "Slosher archetype",
  "a wave of thick ink landing on the ground, heavy splash", bus="Weapons")
S("SplatlingSpin", G, "Replace", 2.0, "Gyre Splatling spinning up (Gun Game)",
  "Splatling archetype StartLoop",
  "motorized gatling barrel spinning, whirring plastic motor with sloshing ink inside, seamless loop",
  loop=True, bus="Weapons")
S("SplatlingReady", G, "Replace", 0.6, "Gyre Splatling fully spun up",
  "Splatling archetype PlayCue",
  "spin-up complete, a click and a short rising ding", bus="Weapons")
S("ShootSplatling", G, "Replace", 0.5, "Gyre Splatling stream shot",
  "FeedbackMap.shotCues Splatling",
  "very fast ink stream shot, quick wet 'tsk' pop", variants=2, bus="Weapons")
S("SplatlingWind", G, "Replace", 1.0, "Gyre Splatling winds down",
  "Splatling archetype PlayCue",
  "gatling barrels winding down, motor whirr slowing to a stop", bus="Weapons")
S("EmptyClick", G, "Replace", 0.5, "Trigger pulled with an empty ink tank / magazine",
  "FXController (FXConfig EmptyClick)",
  "dry empty trigger click with a hollow sputter of air, out of ink", bus="Weapons")
S("ReloadStart", G, "Replace", 0.7, "Reload starts (pitch follows each gun's reload time)",
  "WeaponController",
  "ink cartridge popping out of a toy rifle, plastic latch click and a wet slurp", bus="Weapons")
S("ReloadEnd", G, "Replace", 0.6, "Reload done",
  "WeaponController",
  "ink cartridge snapped into a toy rifle, firm plastic clack and a short liquid glug", bus="Weapons")
S("ShotgunReload", G, "New", 0.9, "Ink Shotgun reload (shells going in)",
  "WeaponController reload for the Shotgun (today ReloadStart / ReloadEnd)",
  "loading shells into a chunky plastic ink shotgun, two quick shell clicks and a final pump clack", bus="Weapons")
S("SniperReload", G, "New", 1.0, "Ink Sniper reload",
  "WeaponController reload for the Charger (today ReloadStart / ReloadEnd)",
  "reloading an ink sniper, a cartridge sliding out and a new one locked in with a heavy bolt clack",
  bus="Weapons")
S("WeaponSwitch", G, "Replace", 0.6, "Swapping guns (1 / 2 / scroll)",
  "WeaponController",
  "quick weapon swap, cloth rustle and a plastic gun raised with a light click", bus="Weapons")
S("ZoomIn", G, "New", 0.5, "Right mouse: aim down sights (every gun but the sniper)",
  "WeaponController zoom start (Shared/Weapons/Zoom)",
  "quick aim down sights, soft cloth shuffle and a light optical click", bus="Weapons")
S("ZoomOut", G, "New", 0.5, "Right mouse released: sights down",
  "WeaponController zoom end",
  "lowering a rifle from the shoulder, soft cloth shuffle with a lighter click", bus="Weapons")
S("ScopeIn", G, "New", 0.6, "Ink Sniper scope zoom in",
  "WeaponController zoom start when the gun is the Charger",
  "sniper scope zooming in, glassy mechanical lens twist with a subtle rising whir", bus="Weapons")
S("InspectHandle", G, "New", 1.2, "V: inspecting the gun",
  "WeaponController inspect (InspectConfig.Sounds)",
  "inspecting a toy ink rifle in the hands, soft plastic taps, a flip, a gentle liquid slosh inside",
  bus="Weapons", who="only the inspecting player")
S("MeleeSwing", G, "New", 0.5, "F: quick melee swing",
  "MeleeConfig.Sounds.Swing (today RollerFlick)",
  "fast swing of a gun stock through the air, sharp whoosh", bus="Weapons")
S("MeleeHitBody", G, "New", 0.5, "Quick melee connects with an enemy",
  "MeleeConfig.Sounds.HitBody (today InkHitBody)",
  "gun butt bonking a gooey character, hollow 'bonk' thud with a squishy splat", bus="Weapons")
S("MeleeHitWall", G, "New", 0.5, "Quick melee hits a wall",
  "MeleeConfig.Sounds.HitWall (today InkHitWall)",
  "plastic gun butt thudding against a wall with a small wet smack", bus="Weapons")

# -------------------------------------------------------------------------------------------- trails and impacts
T = "trails"
S("ShotWhizz", T, "New", 0.5, "An enemy round flies past your head (near miss)",
  "ProjectileRenderer: a remote round's path passes within ~6 studs of the camera",
  "a fast glob of ink whizzing past the ear, short doppler fly-by whiz", variants=3)
S("SniperWhizz", T, "New", 0.6, "An enemy sniper beam cracks past you",
  "ProjectileRenderer: a remote Charger beam passes within ~10 studs of the camera",
  "a high-speed ink beam cracking past the ear, sharp snap with a quick whoosh")
S("RocketFly", T, "New", 1.5, "An RPG rocket in flight (follows the rocket)",
  "ProjectileRenderer Rocket kind: StartLoop at the rocket, Stop on impact",
  "cartoon rocket flying through the air, steady hissing thrust with a slight whistle, seamless loop", loop=True)
S("SplatSmall", T, "Replace", 0.5, "A round splats on the floor",
  "FeedbackMap.splat (floor)",
  "small wet paint splat on the ground, juicy squish", variants=3)
S("InkHitWall", T, "Replace", 0.5, "A round splats on a wall",
  "FeedbackMap.splat (wall)",
  "glob of ink slapping against a wall, wet smack", variants=2)
S("SplatBig", T, "Replace", 0.8, "A big splat (grenade, rocket, burst)",
  "FeedbackMap.splat (big radius)",
  "large paint splash hitting the ground, big juicy splat with droplets")
S("InkHitBody", T, "Replace", 0.5, "A round hits a player or bot",
  "FXController (FeedbackMap.bodyHit)",
  "ink round hitting a character, squishy wet impact with a soft thud", variants=2)
S("InkDrip", T, "Replace", 0.6, "Ink dripping off a wall or ledge",
  "FXController",
  "a few droplets of ink dripping onto a hard surface, tiny wet plips", variants=2)

# ---------------------------------------------------------------------------------------------------- abilities
A = "abilities"
S("BombThrow", A, "Replace", 0.6, "G: Ink Grenade thrown",
  "FXController",
  "throwing a squishy ink grenade, quick arm whoosh with a rubbery release")
S("GrenadeBounce", A, "New", 0.5, "Ink Grenade bounces",
  "FXController onSubEvent Bounced (today SplatSmall at pitch 1.3)",
  "rubbery ink-filled grenade bouncing on the ground, wet boing thud", variants=2)
S("BombBeep", A, "Wire", 0.4, "Ink Grenade fuse ticks (speeding up) before it bursts",
  "cue exists but is never played: call it on the fuse ticks, closer together toward the burst",
  "soft wet fuse tick of an ink grenade, a small muted bubbly 'tuk', gentle, not a beep",
  note="You rejected a harsh beep before (tester plan S9): this is a soft wet tick.")
S("BombExplode", A, "Replace", 1.4, "Ink Grenade bursts",
  "FXConfig BombExplode",
  "ink grenade bursting, punchy wet boom with a big splatter of paint flying out")
S("SpecialActivate", A, "Replace", 1.0, "X: special activated (Tidal Slam or Ink Tempest)",
  "FXController",
  "special power activating, rising energetic whoosh with sparkles and bubbling ink")
S("SlamRise", A, "New", 0.8, "Tidal Slam: the jump up before the slam",
  "SubSpecialController Slam rise",
  "a character launching upward with a rushing whoosh and dripping ink")
S("SpecialSlam", A, "Replace", 1.6, "Tidal Slam hits the ground",
  "SubSpecialController / FXController",
  "massive ground slam, a heavy body hitting the floor with a deep boom and a huge wave of ink splashing outward")
S("TempestThrow", A, "New", 0.6, "Ink Tempest canister thrown",
  "SubSpecialController Storm throw",
  "throwing a small metal canister, whoosh with a hollow tumbling clink")
S("TempestCloud", A, "New", 1.5, "Ink Tempest cloud forms",
  "SubSpecialController Storm cloud spawn",
  "a thick ink storm cloud bursting into existence, a heavy puff and a low rumbling swell")
S("StormRain", A, "Replace", 3.0, "Ink Tempest raining (6.5 s)",
  "FXController StartLoop",
  "heavy rain of ink drops pattering on the ground, steady wet patter, seamless loop", loop=True)
S("StormThunder", A, "Replace", 1.8, "Ink Tempest thunder",
  "FXController",
  "cartoon thunder crack with a deep rolling rumble")
S("TempestEnd", A, "New", 1.0, "Ink Tempest fizzles out",
  "SubSpecialController Storm end",
  "storm cloud fizzling out, soft dissipating hiss with a few last drips")
S("SpecialReady", A, "Replace", 1.0, "Special meter full",
  "FXController",
  "special ability fully charged, bright magical rising shimmer with a bubbly pop at the end", bus="UI")
S("AbilityDenied", A, "New", 0.4, "Pressing X / G / F / C while it isn't ready (cooldown, no ink, 5 s lock)",
  "WeaponController / SubSpecialController / MovementController refusals",
  "short muted denial buzz, soft rubbery 'bonk'", bus="UI")
S("SlideStart", A, "New", 0.7, "C: slide",
  "MovementController slide start (SlideConfig)",
  "fast slide along a wet floor, quick sliding swoosh with squeaky splashing", bus="Movement")
S("EmoteWheelOpen", A, "New", 0.5, "B: emote wheel opens",
  "EmoteController/EmoteWheel open",
  "a radial menu popping open, soft bubbly whoosh", style=UI, bus="UI")
S("EmoteWave", A, "New", 1.0, "Emote: Wave",
  "EmoteController play (EmoteConfig Wave)",
  "friendly cartoon swish with a soft bright chime", style=STINGER)
S("EmoteCheer", A, "New", 1.5, "Emote: Cheer",
  "EmoteController play (Cheer)",
  "party horn toot with a confetti pop and sparkles", style=STINGER)
S("EmoteDance", A, "New", 4.5, "Emote: Dance (4.8 s)",
  "EmoteController play (Dance)",
  "short funky upbeat bass groove with claps and a wet bubble pop on the beat, fun dance loop",
  infl=0.45, style="short video game music loop, playful cartoon style, no voice, no speech")
S("EmotePoint", A, "New", 0.6, "Emote: Point",
  "EmoteController play (Point)",
  "quick cartoon 'pew' pointing stinger with a tiny sparkle", style=STINGER)
S("EmoteLaugh", A, "New", 1.2, "Emote: Laugh",
  "EmoteController play (Laugh)",
  "playful cartoon creature giggle, high-pitched squeaky chuckle, no words",
  style="cartoon game character sound effect, no music, no words")
S("EmoteSalute", A, "New", 1.0, "Emote: Salute",
  "EmoteController play (Salute)",
  "crisp snare drum roll ending in a tight cymbal tap", style=STINGER)

# ----------------------------------------------------------------------------------------------------- movement
M = "movement"
S("SquidIn", M, "Replace", 0.5, "Shift: dive into your ink (squid form)",
  "FeedbackMap.formCue",
  "diving into a puddle of ink, quick gloopy 'bloop' plunge", bus="Movement")
S("SquidOut", M, "Replace", 0.5, "Pop back out to kid form",
  "FeedbackMap.formCue",
  "popping out of an ink puddle, quick wet 'shloop' pop", bus="Movement")
S("SwimSplash", M, "Replace", 0.6, "Breaking the ink surface while swimming",
  "FXController",
  "splashy spray of ink as a swimmer breaks the surface", bus="Movement")
S("SwimLoop", M, "Replace", 2.0, "Swimming through your ink",
  "FXController StartLoop",
  "swimming fast through thick liquid ink, muffled wet swooshing, seamless loop", loop=True, bus="Movement")
S("ClimbLoop", M, "Replace", 2.0, "Swimming up a wall",
  "FXController StartLoop",
  "climbing up a wall through thick ink, sticky squelchy upward swimming, seamless loop", loop=True,
  bus="Movement")
S("EnemyInkSizzle", M, "Replace", 2.0, "Standing in enemy ink",
  "FXController StartLoop",
  "standing in acidic enemy ink, sizzling fizzing bubbles, seamless loop", loop=True, bus="Movement")
S("Jump", M, "Replace", 0.5, "Jump",
  "FXController",
  "light springy jump, soft squishy push off", bus="Movement")
S("Land", M, "Replace", 0.5, "Landing (louder from higher)",
  "FXController (FeedbackMap.landing)",
  "landing from a jump onto a hard floor, soft thud with a squish", bus="Movement")
S("StepDry", M, "Replace", 0.5, "Footstep on dry ground",
  "FXController footsteps",
  "a single sneaker footstep on hard concrete, short", variants=3, bus="Movement")
S("StepInk", M, "Replace", 0.5, "Footstep in your team's ink",
  "FXController footsteps",
  "a single footstep in a shallow puddle of paint, small squelch", variants=3, bus="Movement")
S("StepEnemy", M, "Replace", 0.5, "Footstep in enemy ink",
  "FXController footsteps",
  "a single sticky footstep in gooey ink, tacky squelch", variants=2, bus="Movement")
S("FallInWater", M, "New", 1.0, "Falling into the sea / deep water (an environment splat)",
  "Elimination with no killer from a sea / kill volume (today only SplattedSelf)",
  "a body plunging into deep water, big heavy splash with bubbling underwater gurgle", bus="Movement")
S("JumpPad", M, "New", 0.9, "Jump pad launch (TestingMap pads, 40 studs)",
  "MovementController GrantLaunch (JumpPadConfig)",
  "bouncy launch pad, big springy 'boing' with a whoosh upward", bus="Movement")

# ----------------------------------------------------------------------------------------------------- teleport
P = "teleport"
S("MapOpen", P, "New", 0.7, "M: Super Jump map opens",
  "MapController open (today ui_* aliases only)",
  "a holographic map unfolding, airy whoosh with a soft digital shimmer", style=UI, bus="UI")
S("MapHover", P, "New", 0.5, "Cursor over a teammate's marker",
  "MapController / TargetPins hover (today ui_hover)",
  "soft bubbly blip hovering over a map marker", style=UI, bus="UI")
S("MapLock", P, "New", 0.6, "Teammate picked as the Super Jump target",
  "MapController select (today ui_confirm)",
  "locking onto a target, firm confirm click with a rising liquid bloop", style=UI, bus="UI")
S("MapClose", P, "New", 0.5, "Map closed (X / M again)",
  "MapController close (today ui_back)",
  "a holographic map folding away, short reverse whoosh", style=UI, bus="UI")
S("SuperJumpCharge", P, "New", 1.0, "Super Jump charging (the 0.75 s flood of the well)",
  "MapController jump start, before the launch",
  "charging a super jump, liquid ink rising and bubbling up quickly, building pressure")
S("SuperJump", P, "Replace", 1.0, "Super Jump launch",
  "FXController / MapController (alias super_jump)",
  "a huge launch into the sky, powerful rising whoosh with a wet splash")
S("SuperJumpFly", P, "New", 2.0, "Flying through the air on the Super Jump",
  "JumpMarkers flight: StartLoop on launch, Stop on landing",
  "flying through the air at high speed, rushing wind with a whistling streak, seamless loop", loop=True)
S("SuperJumpMarker", P, "New", 1.2, "Landing marker appears (everyone near it hears where you'll land)",
  "JumpMarkers marker spawn (3D at the marker)",
  "warning hum of an incoming landing spot, pulsing low wobble with a bubbling ring", who="3D, everyone near")
S("SuperJumpLand", P, "Replace", 1.2, "Super Jump landing",
  "FXController / JumpMarkers",
  "landing from a super jump, heavy splashdown impact with a big ink splash", who="3D, everyone near")
S("TeleportOut", P, "New", 1.5, "TELEPORTING screen: leaving for another server (matchmaking trip)",
  "MatchTripController / UI.TeleportScreen show",
  "a swirling portal whoosh pulling inward, magical liquid swirl", bus="UI")
S("TeleportIn", P, "New", 1.2, "Arriving on the new server",
  "MatchTripController arrival / TeleportScreen hide",
  "arriving through a portal, bright outward whoosh and a splash", bus="UI")
S("Respawn", P, "Replace", 1.0, "Respawn at base (and after a SPAWN)",
  "MatchHud respawn",
  "respawning, an ink puddle bursting up into a character, bright bubbly pop with a shimmer", bus="UI")

# ----------------------------------------------------------------------------------------------------- spectate
SP = "spectate"
S("SpectateIn", SP, "New", 1.0, "Death cam starts: the camera leaves your body for the killer",
  "MatchHud/DeathCam start (CameraController Spectate)",
  "camera swooping away, soft muffled whoosh as if suddenly hearing underwater", bus="UI")
S("SpectateLoop", SP, "New", 4.0, "While spectating: a low muffled bed (with the effects bus muffled)",
  "DeathCam running: StartLoop; plus an EqualizerSoundEffect on the SFX/Weapons buses",
  "low muffled ambient drone, soft underwater room tone, calm, seamless loop", loop=True, infl=0.45, bus="UI")
S("SpectateSwitch", SP, "New", 0.6, "Spectate target changes (killer lost, orbit, admin switches player)",
  "DeathCam chooseTarget change / AdminSpectate target change",
  "quick camera cut swish, short airy swipe", style=UI, bus="UI")
S("RespawnTick", SP, "New", 0.4, "3-2-1 respawn ticks while dead",
  "AudioController refreshRespawnTicks (today CountdownTick)",
  "soft countdown tick, a muted wooden tock", style=UI, bus="UI")
S("RespawnReady", SP, "New", 0.8, "RESPAWN NOW becomes available",
  "SplattedScreen respawn-ready state",
  "respawn available, bright inviting chime with a bubbly rise", style=UI, bus="UI")
S("SpectateOut", SP, "New", 0.8, "Death cam ends: rushing back to your body under the splat wipe",
  "DeathCam Stop(true)",
  "camera rushing back to the player, reverse whoosh into a splash", bus="UI")
S("AdminSpectateOn", SP, "New", 0.6, "Admin `spectate <player>` starts",
  "AdminSpectate attribute set",
  "surveillance camera switching on, soft electronic beep and a lens zoom", style=UI, bus="UI")
S("AdminSpectateOff", SP, "New", 0.5, "Admin spectate ends",
  "AdminSpectate attribute cleared",
  "surveillance camera switching off, soft descending beep", style=UI, bus="UI")

# ------------------------------------------------------------------------------------------------------- combat
C = "combat"
S("HitMarker", C, "Replace", 0.5, "Your round hits an enemy",
  "AudioCues.combatFeedback",
  "crisp hit confirmation tick, short punchy plastic 'tock' with a tiny wet click, game UI hit marker",
  style=UI, bus="UI")
S("Headshot", C, "Replace", 0.6, "Headshot hit",
  "AudioCues.combatFeedback (Zone Head)",
  "satisfying critical hit 'ding', bright metallic ping with a juicy pop", style=UI, bus="UI")
S("HitImmune", C, "Replace", 0.5, "Hit on a shielded / spawn-protected enemy",
  "AudioCues.combatFeedback (Blocked)",
  "ink bouncing off a shield, dull rubbery deflect 'bwomp' with a glassy plink", bus="UI")
S("Hurt", C, "Replace", 0.5, "You take a hit",
  "AudioCues.damageTaken",
  "character taking a hit of ink, squishy splatting impact")
S("SplatEnemy", C, "Replace", 0.8, "You splat an enemy",
  "AudioCues.elimination",
  "enemy eliminated, juicy balloon-like pop of ink with a satisfying ding", bus="UI")
S("AssistConfirm", C, "New", 0.6, "You get an assist",
  "XPFeed Assist line / KillRewards Assist",
  "softer confirmation pop with a light chime", style=UI, bus="UI")
S("SplattedSelf", C, "Replace", 1.2, "You are splatted",
  "AudioCues.elimination (self)",
  "a big gooey body splat with a descending wobble", bus="UI")
S("AllySplatted", C, "Replace", 0.8, "A teammate is splatted",
  "AudioCues.elimination (ally)",
  "soft low bubbly bloop, a little somber", bus="UI")
S("FirstSplat", C, "New", 1.0, "Kill banner: First Splat of the match",
  "Final/Announce kill banner (KillFeats First)",
  "first elimination of the match, bright punchy hit with a sparkle", style=STINGER, bus="UI")
S("DoubleSplat", C, "New", 0.9, "Kill banner: Double Splat",
  "Final/Announce (KillFeats Chain 2)",
  "two quick juicy pops followed by a rising chime", style=STINGER, bus="UI")
S("TripleSplat", C, "New", 1.0, "Kill banner: Triple Splat",
  "Final/Announce (KillFeats Chain 3)",
  "three quick juicy pops followed by a higher rising chime", style=STINGER, bus="UI")
S("QuadSplat", C, "New", 1.1, "Kill banner: Quad Splat",
  "Final/Announce (KillFeats Chain 4)",
  "four rapid juicy pops into a bright triumphant chime", style=STINGER, bus="UI")
S("MultiSplat", C, "New", 1.4, "Kill banner: Multi Splat (5+)",
  "Final/Announce (KillFeats Multi)",
  "rapid burst of juicy pops into a big sparkling triumphant hit", style=STINGER, bus="UI")
S("Shutdown", C, "New", 1.0, "Kill banner: Shutdown (ended an enemy streak)",
  "Final/Announce (KillFeats Shutdown)",
  "heavy stomp hit with a crash, ending something big", style=STINGER, bus="UI")
S("Revenge", C, "New", 1.0, "Kill banner: Revenge",
  "Final/Announce (KillFeats Revenge)",
  "payback, a sharp whip crack with a rising zing", style=STINGER, bus="UI")
S("Dominating", C, "New", 1.2, "Kill banner / XP line: Dominating!",
  "XPFeed Dominating line",
  "dominating, powerful bass drop hit with a sparkle", style=STINGER, bus="UI")
S("XpFeedPop", C, "New", 0.5, "An XP Feed line appears (Kill +XP, Headshot +XP…)",
  "Final/XPFeed line in",
  "soft bubbly pop as a line of text appears", style=UI, bus="UI")
S("PointsPop", C, "New", 0.5, "The +5p points feed pops",
  "CombatTextScreen.PointsFeed",
  "tiny cheerful bloop for gaining points", style=UI, bus="UI",
  note="The +5p feed has been off on your HUD since 10-16 (GameplayHUDNew D12): this only plays if it comes back.")
S("ScorePop", C, "New", 0.5, "A team's score box bumps on the top bar",
  "MatchHud Ui.bump (score pop)",
  "short punchy plastic thump of a score counter bumping", style=UI, bus="UI")
S("Leading", C, "New", 1.0, "\"Leading!\": your team takes the lead",
  "Final top bar Leading tag shows",
  "your team takes the lead, upbeat rising two-note synth stinger", style=STINGER, bus="UI")
S("LeadLost", C, "New", 1.0, "Your team loses the lead",
  "Final top bar Leading tag moves to the enemy",
  "falling two-note synth stinger, the lead is lost", style=STINGER, bus="UI")
S("LowInk", C, "Replace", 0.5, "Ink tank low",
  "FXController",
  "low ink warning, hollow wet suction blip", style=UI, bus="UI")
S("RefillFull", C, "Replace", 0.8, "Ink tank full again",
  "FXController",
  "ink tank refilled, liquid filling up with a gentle bubbly glug and a soft click", bus="UI")
S("CoinPickup", C, "Keep", 0.5, "A coin of the coin drop reaches you (pitch rises on a run)",
  "FXController onCoinCollected (FXConfig.CoinDrop.Sound)",
  "bright cartoon coin pickup, short sparkly 'bling' with a tiny wet pop", style=UI, bus="UI",
  note="You picked the Daily Sounds coin on 10-08: it stays unless you choose this one.")
S("BaseFieldBump", C, "New", 0.6, "Bumping the enemy base's force field",
  "BaseFieldController push",
  "bumping into an energy barrier, wobbly jelly-like zap")
S("ShotBlocked", C, "New", 0.5, "A shot dies on a base force-field panel",
  "ProjectileRenderer impact on a BaseField panel",
  "a glob of ink fizzling against an energy shield, short electric zap with a sizzle")
S("GrenadeReady", C, "New", 0.6, "Grenade cooldown finished (G ready again)",
  "SubWeapon cooldown end (HUD ability slot)",
  "soft bubbly ready ping, small and pleasant", style=UI, bus="UI")
S("MapAmbience", C, "New", 4.0, "Optional: quiet map ambience between fights",
  "MusicDirector / AudioController: one loop per map while Playing",
  "quiet outdoor arena ambience, light breeze, distant birds, faint water lapping, calm, seamless loop",
  loop=True, infl=0.45, style="ambient background sound, no music, no voice", note="Optional extra; off unless you want it.")
S("LowHealth", C, "New", 2.0, "Optional: heartbeat under 20 % HP (off by default)",
  "GameplayScreen health low pulse (0-20 %)",
  "soft muffled heartbeat, slow, seamless loop", loop=True, bus="UI",
  note="Optional extra; off unless you want it.")

# -------------------------------------------------------------------------------------------------------- match
MA = "match"
S("Ready", MA, "Replace", 1.5, "\"Ready?\" before the round",
  "AudioCues callout Ready",
  "get ready, punchy drum hit with rising tension", style=STINGER, bus="UI")
S("GoHorn", MA, "Replace", 1.5, "\"GO!\" round start",
  "AudioCues callout Go / banner RoundStart",
  "match start, loud party air horn blast with a splash", style=STINGER, bus="UI")
S("CountdownTick", MA, "Replace", 0.4, "Pre-round countdown tick",
  "AudioController",
  "pre-match countdown tick, crisp woodblock", style=UI, bus="UI")
S("OneMinute", MA, "Replace", 1.2, "1 minute left",
  "AudioCues callout OneMinuteLeft",
  "one minute left alert, bright double whistle-like synth alert", style=STINGER, bus="UI")
S("ThirtySeconds", MA, "New", 1.0, "30 seconds left",
  "HudCallouts 30 s call-out (no sound today)",
  "thirty seconds left, quicker urgent double beep alert", style=STINGER, bus="UI")
S("FinalCount", MA, "Replace", 0.4, "Last 10 seconds tick",
  "AudioCues callout Countdown",
  "final countdown tick, tense clock tick with a small metallic ping", style=UI, bus="UI")
S("Overtime", MA, "Replace", 1.2, "Overtime",
  "AudioCues callout Overtime",
  "overtime, tense rising siren-like synth whoop", style=STINGER, bus="UI")
S("TimesUp", MA, "Replace", 2.0, "Time's up",
  "AudioCues callout TimesUp",
  "time's up, a referee whistle blast followed by a cartoon gong splash", style=STINGER, bus="UI")
S("FlagTaken", MA, "Replace", 1.0, "CTF: your team grabs the enemy flag",
  "AudioCues banner FlagTaken (your team's grab)",
  "flag grabbed, alert whoosh with a quick rising alarm blip", style=STINGER, bus="UI")
S("FlagDropped", MA, "Replace", 0.8, "CTF: a flag is dropped",
  "AudioCues banner FlagDropped",
  "flag dropped, a heavy thud with a falling tone", style=STINGER, bus="UI")
S("FlagReturned", MA, "Replace", 1.0, "CTF: a flag goes home",
  "AudioCues banner FlagReturned",
  "flag returned, a quick rewinding whoosh into a chime", style=STINGER, bus="UI")
S("FlagCaptured", MA, "Replace", 2.0, "CTF: your team captures a flag",
  "AudioCues banner FlagCaptured (your team scores)",
  "flag captured, big celebratory cymbal crash with a rising fanfare hit", style=STINGER, bus="UI")
S("FlagStolen", MA, "New", 1.0, "CTF: the enemy grabs YOUR flag (bad news)",
  "AudioCues banner FlagTaken when the carrier is an enemy",
  "alarm, our flag was stolen, urgent wobbling two-tone siren blip", style=STINGER, bus="UI")
S("FlagLost", MA, "New", 1.6, "CTF: the enemy captures your flag",
  "AudioCues banner FlagCaptured when the enemy scores",
  "the enemy scored, heavy low brass-like stab with a falling wobble", style=STINGER, bus="UI")
S("GunGameUpgrade", MA, "New", 1.0, "Gun Game: you move up to the next gun",
  "GunGameMode weapon advance (client)",
  "weapon upgrade, mechanical click-clack with a rising power-up zing", bus="UI")
S("JudgeDrumroll", MA, "Replace", 2.4, "Judging: drumroll",
  "ResultsTimeline",
  "snare drum roll building suspense", style=STINGER, bus="UI")
S("JudgeReveal", MA, "Replace", 1.5, "Judging: the result",
  "ResultsTimeline",
  "cymbal crash reveal with a splash", style=STINGER, bus="UI")
S("Victory", MA, "Replace", 3.0, "Victory",
  "ResultsTimeline / MatchEndShow",
  "victory fanfare, short triumphant cheerful brass and drums jingle", infl=0.45,
  style="short video game victory jingle, bright cartoon orchestra, no voice, no speech", bus="UI")
S("Defeat", MA, "Replace", 3.0, "Defeat",
  "ResultsTimeline",
  "defeat jingle, short playful sad descending trombone-like tune", infl=0.45,
  style="short video game defeat jingle, cartoon orchestra, no voice, no speech", bus="UI")
S("DrawJingle", MA, "Replace", 2.0, "Draw",
  "ResultsTimeline",
  "draw result, neutral quirky two-chord stinger", style=STINGER, bus="UI")
S("MvpReveal", MA, "Replace", 1.8, "MVP shot",
  "ResultsTimeline",
  "MVP reveal, spotlight whoosh with a sparkling cymbal swell", style=STINGER, bus="UI")
S("PodiumHit", MA, "New", 1.0, "Top 3: each podium card lands (3rd, 2nd, 1st)",
  "Top3Screen reveal (today LevelUp)",
  "podium reveal, punchy drum hit with sparkles", style=STINGER, bus="UI")
S("LineupPop", MA, "Replace", 0.6, "Line-up: a player card pops in",
  "ResultsTimeline",
  "a player card popping in, bright pop with a short chime", style=UI, bus="UI")
S("XpTick", MA, "Replace", 0.4, "XP / coin counter tick on the results",
  "ResultsTimeline / Menus",
  "XP counter tick, tiny crisp click", style=UI, bus="UI")
S("LevelUp", MA, "Replace", 2.0, "Level up",
  "ResultsTimeline / Profile",
  "level up, bright ascending arpeggio chime with a burst of sparkles", style=STINGER, bus="UI")
S("QuestComplete", MA, "New", 1.5, "\"Quest Completed\" banner",
  "QuestController.QuestToast show",
  "quest completed, cheerful sparkly success chime with a satisfying stamp", style=STINGER, bus="UI")
S("RankUp", MA, "New", 2.0, "Ranked: rank up",
  "RankedController rank change (up)",
  "rank up, powerful rising whoosh into a triumphant chime", style=STINGER, bus="UI")
S("RankDown", MA, "New", 1.2, "Ranked: rank down",
  "RankedController rank change (down)",
  "rank down, soft descending whoosh with a muted low tone", style=STINGER, bus="UI",
  note="Ranked has no rank-change screen yet: RankUp / RankDown wait for it.")

# ----------------------------------------------------------------------------------------------------------- ui
U = "ui"
S("UiHover", U, "Replace", 0.5, "Pointer over a button",
  "UiFx / Menus",
  "very soft subtle UI hover tick, tiny bubbly blip", style=UI, bus="UI")
S("UiClick", U, "Replace", 0.5, "Button press",
  "UiFx / Menus",
  "crisp UI button click, juicy plastic tap", variants=2, style=UI, bus="UI")
S("UiConfirm", U, "Replace", 0.6, "Confirm / SPAWN / Join",
  "UiFx / Menus / Matchmaking",
  "UI confirm, bright satisfying double-tap pop with a tiny chime", style=UI, bus="UI")
S("UiBack", U, "Replace", 0.5, "Back / cancel / close",
  "UiFx / Menus / Matchmaking",
  "UI back, soft hollow downward bloop", style=UI, bus="UI")
S("UiToggle", U, "Replace", 0.5, "Toggle switched on",
  "Menus / Settings",
  "toggle switch on, snappy click with a rising blip", style=UI, bus="UI")
S("UiToggleOff", U, "New", 0.5, "Toggle switched off",
  "Menus / Settings (UiToggle with the new value false)",
  "toggle switch off, snappy click with a falling blip", style=UI, bus="UI")
S("UiSlider", U, "Replace", 0.5, "Slider notch (volume, sensitivity)",
  "Menus / Settings",
  "slider notch tick, very small soft click", style=UI, bus="UI")
S("UiError", U, "Replace", 0.5, "Not allowed / error",
  "UiFx / Menus",
  "UI error, short low rubbery buzz 'bwomp'", style=UI, bus="UI")
S("UiOpen", U, "Replace", 0.6, "Panel opens (Weapons, Inventory, Shop, Settings, Leaderboard)",
  "ScreenPolicy / UiFx",
  "panel opening, quick airy swoosh up", style=UI, bus="UI")
S("UiClose", U, "Replace", 0.5, "Panel closes",
  "ScreenPolicy / UiFx",
  "panel closing, quick airy swoosh down", style=UI, bus="UI")
S("UiTab", U, "New", 0.5, "Switching tabs (Settings pages, Inventory tabs, Leaderboard / Quests)",
  "tab buttons (today UiClick)",
  "switching tabs, light paper-like flick with a soft click", style=UI, bus="UI")
S("UiDrip", U, "Replace", 0.5, "Drip on hovered ink buttons",
  "UiFx drips",
  "a single drop of liquid falling into a puddle, tiny plip", style=UI, bus="UI")
S("UiSplatIn", U, "Replace", 0.8, "Ink splat wipe covers the screen (SPAWN, respawn, panel open wipe)",
  "InkSplatter / GooWipe / UiScreens.OpenWipe",
  "a big splat of ink covering the screen, wet slap", bus="UI")
S("UiSplatClear", U, "Replace", 0.8, "Ink wipe clears",
  "InkSplatter / GooWipe",
  "ink washing away from the screen, splashy wipe", bus="UI")
S("UiNotify", U, "New", 0.6, "Notification pill / admin banner",
  "HUD notification pill, AdminController Banner",
  "notification pop-up, friendly two-tone bubbly ping", style=UI, bus="UI")
S("UiVoteTick", U, "Replace", 0.4, "Map vote countdown tick",
  "UiFx / MapVotingScreen",
  "vote countdown tick, soft clock tick", style=UI, bus="UI")
S("UiVoteLock", U, "Replace", 0.6, "Your map vote locks in",
  "UiFx / MapVotingScreen",
  "vote locked in, chunky stamp with a confirmation click", style=UI, bus="UI")
S("VoteReveal", U, "New", 1.5, "Winning map revealed",
  "MapVotingScreen winner",
  "winning choice revealed, drum hit with a sparkly whoosh", style=STINGER, bus="UI")
S("MatchFound", U, "New", 1.5, "Matchmaking: match found",
  "MatchmakingController Banner (found)",
  "match found, energetic rising whoosh with a bright alert chime", style=STINGER, bus="UI")
S("EmoteSelect", U, "New", 0.5, "Emote picked on the wheel",
  "EmoteWheel select",
  "quick soft pop confirming a choice on a radial menu", style=UI, bus="UI")

# -------------------------------------------------------------------------------------------------------- lobby
L = "lobby"
S("UiPurchase", L, "New", 1.2, "Purchase done (coins or Robux)",
  "StoreService / Shop / Weapons Buy success",
  "purchase success, coins jingling into a register with a sparkling chime", style=UI, bus="UI")
S("UiEquip", L, "New", 0.6, "Equip a gun, skin or title",
  "Loadout / Inventory / Titles equip",
  "equip item, firm click-lock with a soft whoosh", style=UI, bus="UI")
S("UiUnlock", L, "New", 1.0, "Something unlocked (passive, skin, title)",
  "Weapons screen passive unlock, Inventory new item",
  "item unlocked, shiny sparkle with a bubbly rising chime", style=UI, bus="UI")
S("UiConsume", L, "New", 0.8, "Inventory: use a boost / consumable",
  "InventoryController Use",
  "using a boost, bubbly gulp with a power-up sparkle", bus="UI")
S("PassTierUp", L, "New", 1.2, "Pass tier unlocked",
  "PassController tier up",
  "tier unlocked, shiny chime with a coin-like ring", style=STINGER, bus="UI")
S("CrateDrop", L, "New", 1.2, "Lobby-plate crate falls from the sky",
  "CrateController drop",
  "a crate falling from the sky, descending whistle", bus="SFX")
S("CrateLand", L, "New", 0.8, "Crate lands on the plate",
  "CrateController land",
  "a wooden crate slamming onto the ground with a splat of ink", bus="SFX")
S("CrateShake", L, "New", 1.0, "Crate rattles before it opens",
  "CrateOverlay build-up",
  "a crate rattling and shaking with something inside, wooden rattles", bus="UI")
S("CrateOpen", L, "New", 1.0, "Crate bursts open",
  "CrateOverlay open",
  "crate bursting open, wooden lid pop with a gush of ink", bus="UI")
S("RevealCommon", L, "New", 1.0, "Crate reveal: Common",
  "CrateOverlay reveal (rarity)",
  "simple item reveal, soft pop with a light chime", style=STINGER, bus="UI")
S("RevealRare", L, "New", 1.2, "Crate reveal: Rare",
  "CrateOverlay reveal (rarity)",
  "rare item reveal, bright pop with a sparkling two-note chime", style=STINGER, bus="UI")
S("RevealEpic", L, "New", 1.5, "Crate reveal: Epic",
  "CrateOverlay reveal (rarity)",
  "epic item reveal, magical whoosh into a shimmering chord", style=STINGER, bus="UI")
S("RevealLegendary", L, "New", 2.0, "Crate reveal: Legendary",
  "CrateOverlay reveal (rarity)",
  "legendary item reveal, big dramatic swell into a golden triumphant shimmer", style=STINGER, bus="UI")


def build():
    ids = [e["id"] for e in ENTRIES]
    assert len(ids) == len(set(ids)), "duplicate ids"
    return {"categories": [{"key": k, "title": t} for k, t in CATEGORIES], "entries": ENTRIES}


if __name__ == "__main__":
    data = build()
    here = os.path.dirname(os.path.abspath(__file__))
    with open(os.path.join(here, "catalog.json"), "w") as f:
        json.dump(data, f, indent=1)
    gens = sum(e["variants"] for e in ENTRIES)
    secs = sum(e["dur"] * e["variants"] for e in ENTRIES)
    by = {}
    for e in ENTRIES:
        by[e["status"]] = by.get(e["status"], 0) + 1
    print(f"{len(ENTRIES)} cues, {gens} sounds, {secs:.1f} s of audio, status {by}")
