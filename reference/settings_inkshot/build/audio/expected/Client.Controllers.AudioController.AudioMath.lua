--!strict
--[[
	AudioMath — pure mixing maths for AudioController (no Instances, no clock of its own).

	  taper(v, exponent)        perceptual curve of a 0..1 volume slider (INKWAVE: v^1.5)
	  busVolumes(...)           SoundGroup volumes of the Master / SFX / UI / Music / Weapons / Movement buses
	  busFor(...)               (2026-10-15) the bus a cue plays on (Weapons / Movement -> SFX when not split)
	  voiceVolume(...)          Sound.Volume of one voice (cue gain x sample level x call volume x output gain)
	  pitch(...)                PlaybackSpeed with the cue's random +- jitter
	  duck(...) / duckGain(...) the music duck envelope (INKWAVE AudioEngine.duck: 0.08 s attack, hold,
	                            0.6 s release; overlapping ducks keep the deeper target and the later end)
	  attenuation(...)          InverseTapered roll-off estimate (used to skip inaudible 3D voices)
	  smooth(...)               exponential approach used for loop fades

	Owner: Chat 19.
]]

local AudioMath = {}

export type VolumeSettings = {
	MasterVolume: number,
	SfxVolume: number,
	MusicVolume: number,
	UiVolume: number?, -- (Chat 27B) the UI bus; nil = follow SfxVolume (the pre-27B behaviour)
	WeaponsVolume: number?, -- (2026-10-15) the Weapons bus, on top of SfxVolume; nil = 1
	MovementVolume: number?, -- (2026-10-15) the Movement bus, on top of SfxVolume; nil = 1
}

export type BusGains = {
	Master: number,
	SFX: number,
	UI: number,
	Music: number,
	Weapons: number?, -- (2026-10-15) nil = the SFX gain
	Movement: number?, -- (2026-10-15) nil = the SFX gain
}

export type BusVolumes = {
	Master: number,
	SFX: number,
	UI: number,
	Music: number,
	Weapons: number, -- (2026-10-15)
	Movement: number, -- (2026-10-15)
}

export type DuckState = {
	StartAt: number, -- when this envelope started (seconds, any monotonic clock)
	StartValue: number, -- gain at StartAt (continuity with the previous envelope)
	Target: number, -- held gain (1 - amount)
	HoldUntil: number, -- the release starts here
}

local MAX_SOUND_VOLUME = 10 -- Roblox Sound.Volume upper bound
local MIN_PITCH = 0.05

local function finiteOr(value: any, fallback: number): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return fallback
	end
	return value
end

local function clamp01(value: number): number
	return math.clamp(finiteOr(value, 0), 0, 1)
end

-- Perceptual taper of a volume slider: 0 -> 0, 1 -> 1, v^exponent in between.
function AudioMath.taper(value: number, exponent: number): number
	local v = clamp01(value)
	local e = finiteOr(exponent, 1)
	if e <= 0 then
		e = 1
	end
	return v ^ e
end

--[[
	Bus volumes. With `nested` the Master SoundGroup is the parent of the three others and Roblox
	multiplies the volumes down the hierarchy, so Master carries MasterVolume alone. Without it (flat
	groups) MasterVolume is folded into every bus and Master stays at its gain.
	`duck` (0..1) only lowers the Music bus, as in INKWAVE. The UI bus follows UiVolume (Chat 27B),
	or SfxVolume when a caller does not provide it.
	(2026-10-15, InkShot Settings) Weapons / Movement = taper(SfxVolume) x taper(WeaponsVolume /
	MovementVolume) x their gain (nil = the SFX gain): "Effects" still scales every effect sound, and at the
	new settings' default 1 both buses equal the SFX bus exactly (each sound as loud as it was on SFX).
]]
function AudioMath.busVolumes(settings: VolumeSettings, gains: BusGains, duck: number, exponent: number, nested: boolean): BusVolumes
	local master = AudioMath.taper(settings.MasterVolume, exponent) * finiteOr(gains.Master, 1)
	local sfx = AudioMath.taper(settings.SfxVolume, exponent)
	local uiSetting = settings.UiVolume
	local ui = if uiSetting ~= nil then AudioMath.taper(uiSetting, exponent) else sfx
	local music = AudioMath.taper(settings.MusicVolume, exponent) * clamp01(duck)
	local fold = if nested then 1 else master
	local sfxGain = finiteOr(gains.SFX, 1)
	local weapons = if settings.WeaponsVolume ~= nil then AudioMath.taper(settings.WeaponsVolume, exponent) else 1
	local movement = if settings.MovementVolume ~= nil then AudioMath.taper(settings.MovementVolume, exponent) else 1
	return {
		Master = if nested then master else finiteOr(gains.Master, 1),
		SFX = sfx * finiteOr(gains.SFX, 1) * fold,
		UI = ui * finiteOr(gains.UI, 1) * fold,
		Music = music * finiteOr(gains.Music, 1) * fold,
		Weapons = sfx * weapons * finiteOr(gains.Weapons, sfxGain) * fold,
		Movement = sfx * movement * finiteOr(gains.Movement, sfxGain) * fold,
	}
end

-- (2026-10-15) The bus a cue plays on: its own, or, when `split` is off, the bus that `fallbacks` names for it
-- (AudioConfig.SplitBuses: Weapons / Movement -> SFX, the rollback).
function AudioMath.busFor(bus: string, split: boolean, fallbacks: { [string]: string }?): string
	if split or fallbacks == nil then
		return bus
	end
	return fallbacks[bus] or bus
end

-- Sound.Volume of one voice, clamped to what Roblox accepts.
function AudioMath.voiceVolume(cueGain: number, sampleVolume: number, callVolume: number?, outputGain: number): number
	local call = if callVolume == nil then 1 else math.max(0, finiteOr(callVolume, 0))
	local volume = math.max(0, finiteOr(cueGain, 0)) * math.max(0, finiteOr(sampleVolume, 0)) * call * math.max(
		0,
		finiteOr(outputGain, 1)
	)
	return math.clamp(volume, 0, MAX_SOUND_VOLUME)
end

--[[
	PlaybackSpeed: base pitch x call pitch x (1 + (u * 2 - 1) * jitter), u uniform in [0, 1) (INKWAVE
	AudioEngine.play). Never below 0.05.
]]
function AudioMath.pitch(basePitch: number, callPitch: number?, jitter: number, u: number): number
	local p = math.max(MIN_PITCH, finiteOr(basePitch, 1) * finiteOr(callPitch or 1, 1))
	local j = math.max(0, finiteOr(jitter, 0))
	local r = math.clamp(finiteOr(u, 0.5), 0, 1)
	return math.max(MIN_PITCH, p * (1 + (r * 2 - 1) * j))
end

-- Gain of a duck envelope at `now` (1 = no duck).
function AudioMath.duckGain(state: DuckState?, now: number, attack: number, release: number): number
	if state == nil then
		return 1
	end
	local t = finiteOr(now, 0)
	local a = math.max(1e-3, finiteOr(attack, 0.08))
	local r = math.max(1e-3, finiteOr(release, 0.6))
	if t <= state.StartAt then
		return state.StartValue
	end
	if t < state.StartAt + a then
		local k = (t - state.StartAt) / a
		return state.StartValue + (state.Target - state.StartValue) * k
	end
	if t < state.HoldUntil then
		return state.Target
	end
	if t < state.HoldUntil + r then
		local k = (t - state.HoldUntil) / r
		return state.Target + (1 - state.Target) * k
	end
	return 1
end

-- A new duck envelope: `amount` 0..1 is how much the gain drops, `seconds` how long it holds.
function AudioMath.duck(previous: DuckState?, now: number, amount: number, seconds: number, attack: number, release: number): DuckState
	local current = AudioMath.duckGain(previous, now, attack, release)
	local target = 1 - clamp01(amount)
	local holdUntil = now + math.max(1e-3, finiteOr(attack, 0.08)) + math.max(0, finiteOr(seconds, 0))
	if previous ~= nil and now < previous.HoldUntil then
		target = math.min(target, previous.Target)
		holdUntil = math.max(holdUntil, previous.HoldUntil)
	end
	return { StartAt = now, StartValue = current, Target = target, HoldUntil = holdUntil }
end

-- True once the envelope has fully released (the duck state can be dropped).
function AudioMath.duckFinished(state: DuckState?, now: number, release: number): boolean
	return state == nil or now >= state.HoldUntil + math.max(1e-3, finiteOr(release, 0.6))
end

--[[
	Roblox InverseTapered roll-off, approximated: full volume inside `minDistance`, the inverse curve
	(min / d) that tapers linearly to 0 at `maxDistance`.
]]
function AudioMath.attenuation(distance: number, minDistance: number, maxDistance: number): number
	local d = math.max(0, finiteOr(distance, 0))
	local lo = math.max(1e-3, finiteOr(minDistance, 1))
	local hi = math.max(lo, finiteOr(maxDistance, lo))
	if d <= lo then
		return 1
	end
	if d >= hi then
		return 0
	end
	local inverse = lo / d
	local linear = (hi - d) / (hi - lo)
	return math.min(inverse, linear)
end

-- Exponential approach of `current` to `target` with rate `lambda` over `dt` (frame-rate independent).
function AudioMath.smooth(current: number, target: number, lambda: number, dt: number): number
	return target + (current - target) * math.exp(-math.max(0, lambda) * math.max(0, dt))
end

return table.freeze(AudioMath)
