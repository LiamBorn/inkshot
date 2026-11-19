--!strict
--[[
	FeedbackMap — which feedback a world event produces (pure; INKWAVE @ 53b9aa3 main.js:406-481,
	fxHooks.js, weapons.js:632-653 / 1108, actor.js:259-591). FXController turns the answers into
	AudioController cues, particle recipes, camera shake and screen pulses.
	Owner: Chat 19.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local FXConfig = require(ReplicatedStorage.Shared.Config.FXConfig)

local FeedbackMap = {}

local STUDS_PER_METER = 4
local IMPACTS = FXConfig.Impacts
local HITS = FXConfig.Hits
local SHAKE = FXConfig.Shake
local STEPS = FXConfig.Footsteps
local LOOPS = FXConfig.Loops
local ID = CharacterState.Id

export type SplatFeedback = {
	Recipe: string,
	Cue: string,
	Volume: number,
}

export type ShotCue = {
	Cue: string,
	Volume: number,
	Pitch: number,
	Delay: number,
}

export type LoopTargets = {
	Swim: { Volume: number, Pitch: number },
	Climb: { Volume: number, Pitch: number },
	Sizzle: { Volume: number, Pitch: number },
}

local function finite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

--[[
	Paint record -> impact recipe and splat cue. nil for records that are not impacts: tiny ones, roller
	bands (Shape "Stripe": the roll loop covers them) and trail drips (round, unstretched and below
	TrailMaxRadius; shot impacts carry their ImpactStretch). Big splats (bombs, bursts) always show.
]]
function FeedbackMap.splat(radius: number, normal: Vector3?, stretch: number?, shape: string?): SplatFeedback?
	if not finite(radius) or radius < IMPACTS.MinRadius then
		return nil
	end
	if radius >= IMPACTS.BigRadius then
		return { Recipe = "PaintImpactBig", Cue = "SplatBig", Volume = IMPACTS.BigVolume }
	end
	if shape == "Stripe" then
		return nil
	end
	local stretched = finite(stretch) and (stretch :: number) > 0
	if not stretched and radius < IMPACTS.TrailMaxRadius then
		return nil
	end
	if normal ~= nil and math.abs(normal.Y) < IMPACTS.WallNormalY then
		return { Recipe = "PaintImpact", Cue = "InkHitWall", Volume = IMPACTS.WallVolume }
	end
	return { Recipe = "PaintImpact", Cue = "SplatSmall", Volume = IMPACTS.SmallVolume }
end

-- Ink hitting a body (weapons.js:1108): volume 0.4 + min(0.45, damage / 260), heavy hits lower.
function FeedbackMap.bodyHit(amount: number): (number, number)
	local damage = if finite(amount) then math.max(0, amount) else 0
	local volume = HITS.BodyVolumeBase + math.min(HITS.BodyVolumeMax, damage * HITS.BodyVolumePerDamage)
	local pitch = if damage >= HITS.HeavyDamage then HITS.HeavyPitch else HITS.LightPitch
	return volume, pitch
end

-- Whether an HP drop seen on a record is a hit (a splash) rather than enemy-ink damage ticks.
function FeedbackMap.isHitDrop(amount: number, state: number): boolean
	if not finite(amount) or amount < HITS.MinHpDrop then
		return false
	end
	if (state == ID.KidEnemyInk or state == ID.SquidEnemyInk) and amount < HITS.EnemyInkTick then
		return false
	end
	return true
end

-- Camera shake for damage taken (main.js:427): only heavy hits move the camera.
function FeedbackMap.hurtShake(amount: number): number
	if not finite(amount) or amount < SHAKE.HeavyHitDamage then
		return 0
	end
	return math.clamp((amount - SHAKE.HeavyHitOffset) / SHAKE.HeavyHitDivisor, 0, SHAKE.HeavyHitMax)
end

function FeedbackMap.formCue(form: string): string
	return if form == "Squid" then "SquidIn" else "SquidOut"
end

-- Landing (actor.js:591): nothing below 3.5 m/s, volume clamp(speed / 14 m/s, 0.25, 0.9).
function FeedbackMap.landing(speed: number): number?
	if not finite(speed) then
		return nil
	end
	local metersPerSecond = math.abs(speed) / STUDS_PER_METER
	if metersPerSecond < 3.5 then
		return nil
	end
	return math.clamp(metersPerSecond / 14, 0.25, 0.9)
end

function FeedbackMap.footstepCue(relation: string?): string
	if relation == "Friendly" then
		return "StepInk"
	elseif relation == "Hostile" then
		return "StepEnemy"
	end
	return "StepDry"
end

function FeedbackMap.footstepVolume(isLocal: boolean, speed: number): number
	local base = if isLocal then STEPS.LocalVolume else STEPS.RemoteVolume
	local s = if finite(speed) then math.max(0, speed) else 0
	return base * math.min(1, STEPS.VolumeBase + s / STEPS.SpeedDivisor)
end

--[[
	Advances a footstep phase (0..1, two steps per gait cycle of `cycleLength` studs). Returns the new
	phase and whether a foot landed this step.
]]
function FeedbackMap.advanceSteps(phase: number, speed: number, dt: number, cycleLength: number): (number, boolean)
	if not finite(speed) or speed < STEPS.MinSpeed or not finite(dt) or dt <= 0 then
		return phase, false
	end
	local length = if finite(cycleLength) and cycleLength > 0 then cycleLength else 6
	local nextPhase = phase + speed / length * dt
	local stepped = math.floor(phase * 2) ~= math.floor(nextPhase * 2)
	return nextPhase % 1, stepped
end

-- Fallback archetypes for the weapons (WeaponConfig, when present, wins).
local ARCHETYPES: { [string]: string } = {
	InkAK = "Shooter",
	SwellRoller = "Roller",
	InkSniper = "Charger",
	InkShotgun = "Shooter",
	InkBurstRifle = "Shooter",
	TidebucketSlosher = "Slosher",
	GyreSplatling = "Splatling",
	InkRPG = "Blaster",
	InkPistol = "Shooter",
}

-- Fallback shot cue families (WeaponConfig `Sound`, when present, wins; else the archetype).
local SOUNDS: { [string]: string } = {
	InkShotgun = "Shotgun",
	InkBurstRifle = "BurstRifle",
	InkRPG = "Rocket",
	InkPistol = "Pistol",
}

function FeedbackMap.archetypeOf(weaponId: any, weaponConfig: any): string?
	if type(weaponId) ~= "string" then
		return nil
	end
	if type(weaponConfig) == "table" then
		local weapons = weaponConfig.Weapons
		local entry = if type(weapons) == "table" then weapons[weaponId] else nil
		if type(entry) == "table" and type(entry.Archetype) == "string" then
			return entry.Archetype
		end
	end
	return ARCHETYPES[weaponId]
end

-- The shot cue family of a weapon (shotCues' first argument): its `Sound`, else its archetype.
function FeedbackMap.soundOf(weaponId: any, weaponConfig: any): string?
	if type(weaponId) ~= "string" then
		return nil
	end
	if type(weaponConfig) == "table" then
		local weapons = weaponConfig.Weapons
		local entry = if type(weapons) == "table" then weapons[weaponId] else nil
		if type(entry) == "table" and type(entry.Sound) == "string" then
			return entry.Sound
		end
		if type(entry) == "table" and type(entry.Archetype) == "string" then
			return entry.Archetype
		end
	end
	return SOUNDS[weaponId] or ARCHETYPES[weaponId]
end

--[[
	Sounds of a shot (INKWAVE weapons.js:330-653 / 745-976 volumes): `isLocal` = my own shot (played
	2D, a bit louder), otherwise a remote ShotFired (positional). `seed` alternates the dualies hands
	like INKWAVE (0.97 / 1.05).
]]
-- Charger laser telegraphs (Chat 12) travel as cosmetic ShotFired messages; they are not shots.
local CHARGE_TELEGRAPHS = { ChargeBegin = true, ChargeHold = true, ChargeEnd = true }

function FeedbackMap.isChargeTelegraph(variant: string?): boolean
	return variant ~= nil and CHARGE_TELEGRAPHS[variant] == true
end

function FeedbackMap.shotCues(archetype: string?, variant: string?, charge: number?, seed: number?, isLocal: boolean?): { ShotCue }
	if FeedbackMap.isChargeTelegraph(variant) then
		return {} -- a charge telegraph, not a shot (the charge loop is driven separately)
	end
	local c = if finite(charge) then math.clamp(charge :: number, 0, 1) else 1
	local mine = isLocal == true
	if archetype == "Shotgun" then
		return {
			{ Cue = "ShootShotgun", Volume = if mine then 0.75 else 0.55, Pitch = 1, Delay = 0 },
			{ Cue = "BlasterPump", Volume = if mine then 0.55 else 0.4, Pitch = 1.1, Delay = 0.3 },
		}
	elseif archetype == "Rocket" then
		return {
			{ Cue = "ShootRocket", Volume = if mine then 0.8 else 0.6, Pitch = 1, Delay = 0 },
			{ Cue = "ShootBlaster", Volume = if mine then 0.5 else 0.35, Pitch = 0.7, Delay = 0 },
		}
	elseif archetype == "Pistol" then
		return { { Cue = "ShootPistol", Volume = if mine then 0.6 else 0.45, Pitch = 1, Delay = 0 } }
	elseif archetype == "BurstRifle" then
		return { { Cue = "ShootBurst", Volume = if mine then 0.55 else 0.4, Pitch = 1, Delay = 0 } }
	elseif archetype == "Dualies" then
		local hand = if finite(seed) and (math.floor(seed :: number) % 2) == 1 then 1.05 else 0.97
		return { { Cue = "ShootDualies", Volume = if mine then 0.5 else 0.36, Pitch = hand, Delay = 0 } }
	elseif archetype == "Splatling" then
		return { { Cue = "ShootSplatling", Volume = if mine then 0.45 else 0.33, Pitch = 1, Delay = 0 } }
	elseif archetype == "Blaster" then
		return {
			{ Cue = "ShootBlaster", Volume = if mine then 0.7 else 0.5, Pitch = 1, Delay = 0 },
			{ Cue = "BlasterPump", Volume = if mine then 0.55 else 0.4, Pitch = 1, Delay = 0.27 },
		}
	elseif archetype == "Charger" then
		return { { Cue = "ShootCharger", Volume = if mine then 0.8 else 0.6, Pitch = 1.08 - 0.16 * c, Delay = 0 } }
	elseif archetype == "Roller" then
		if variant == "Flick" or variant == "FlickVertical" then
			return { { Cue = "RollerFlick", Volume = 0.8, Pitch = 1, Delay = 0 } }
		end
		return {}
	elseif archetype == "Slosher" then
		return { { Cue = "SloshThrow", Volume = if mine then 0.75 else 0.55, Pitch = 1, Delay = 0 } }
	end
	return { { Cue = "ShootShooter", Volume = if mine then 0.55 else 0.4, Pitch = 1, Delay = 0 } }
end

--[[
	Death burst colour: the killer's ink (the burst paint is credited to the killer, handoff 08), else
	the ink hostile to the victim, else the victim's own ink.
]]
function FeedbackMap.deathColor(killerColor: Color3?, hostileColor: Color3?, victimColor: Color3): Color3
	return killerColor or hostileColor or victimColor
end

-- The owner id hostile to a team in a two-team match (1 <-> 2); nil for free-for-all / neutral.
function FeedbackMap.hostileOwner(teamId: any): number?
	if teamId == 1 then
		return 2
	elseif teamId == 2 then
		return 1
	end
	return nil
end

-- Local loop targets (main.js _updateLocalLoops) from the predicted state and velocity.
function FeedbackMap.loopTargets(state: number, velocity: Vector3, alive: boolean): LoopTargets
	local horizontal = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local swimOn = alive and state == ID.SquidSwimming and horizontal > LOOPS.SwimMinSpeed
	local k = math.min(1, horizontal / LOOPS.SwimFullSpeed)
	local climbOn = alive and state == ID.SquidWallSwimming
	local sizzleOn = alive and (state == ID.KidEnemyInk or state == ID.SquidEnemyInk)
	return {
		Swim = {
			Volume = if swimOn then math.min(LOOPS.SwimVolume, k * LOOPS.SwimVolume + LOOPS.SwimVolumeMin) else 0,
			Pitch = LOOPS.SwimPitchMin + math.min(1, k) * LOOPS.SwimPitchRange,
		},
		Climb = {
			Volume = if climbOn then LOOPS.ClimbVolume else 0,
			Pitch = LOOPS.SwimPitchMin + math.min(1, math.abs(velocity.Y) / LOOPS.ClimbFullSpeed),
		},
		Sizzle = { Volume = if sizzleOn then LOOPS.SizzleVolume else 0, Pitch = 1 },
	}
end

return table.freeze(FeedbackMap)
