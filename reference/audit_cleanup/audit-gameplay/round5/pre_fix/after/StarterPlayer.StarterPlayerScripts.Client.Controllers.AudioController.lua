--!strict
--[[
	AudioController — sample-based sound for the whole client (Chat 19). A leaf unit (depends on
	SettingsController only) so every other controller may call it.

	Engine
	  * Buses: SoundGroups Master > SFX / UI / Music under SoundService.InkAudio, driven by the
	    MasterVolume / SfxVolume / MusicVolume settings through the INKWAVE taper (AudioMath); the UI
	    bus follows its own UiVolume setting (Chat 27B). (2026-10-15, InkShot Settings) The Weapons and
	    Movement buses (each with its own "Glue") carry the weapon / movement cues at SfxVolume x
	    WeaponsVolume / MovementVolume; the attribute SplitBuses = false on this module routes them back
	    to SFX (the rollback, applied live).
	  * Cues (Shared/Config/AudioConfig): each INKWAVE sound name plays a verified public sample with
	    the cue's gain, pitch jitter, per-cue voice cap (oldest stolen), merge window (MinGap) and a
	    global voice cap (VoiceAllocator). Voices are pooled per cue (Pool); positional plays use a
	    pooled Attachment on one invisible anchor part (Workspace.InkAudioEmitters) with InverseTapered
	    roll-off, and are skipped beyond the cue's audible distance.
	  * Loops (StartLoop -> handle with Set/Stop and fades), music (SetMusic, crossfades) and ducking
	    of the music bus (Duck).
	  * Everything is created at runtime on the client; nothing plays until a gameplay event does.

	Event audio played here (AudioCues / MusicDirector): match callouts (Notify; TimesUp / Finish = the
	round end's sting), music by match phase (Chat 39: the calm lobby track while the local player is not
	deployed), hit-marker / immune ticks (CombatFeedback), hurt (DamageTaken), kill confirm / splatted / ally
	down + duck (CombatantEliminated; Chat 43: none for a player waiting in the lobby), death-screen respawn
	ticks. (Chat 43) The results stingers (drumroll, reveal, jingle, XP ticks) are played by the HUD's
	round-end sequence (UIController MatchHud/RoundEnd) through :Play, from the frames that show their beats.
	World sounds that need characters or paint are triggered by FXController.

	Public API (CONTRACTS §7 + additive):
	  :Play(cue, position?, data?): boolean        data { Volume?, Pitch?, Delay? }; false = not played
	  :StartLoop(cue, position?, data?): LoopHandle handle:Set({ Volume?, Pitch?, Position? }), :Stop(fade?),
	                                               :IsPlaying()
	  :SetMusic(track?, fade?)   :Duck(amount, seconds)   :StopAll(fade?)   :HasCue(cue)   :GetStats()
	  :StopCue(cue, fade?): number                 (Chat 43) fades out the playing one-shots of a cue
	  :CanRestartLoop(cue): boolean                (audit 2026-11-13, cg#58) switch VoicePriority on and a new loop of
	                                               the cue would steal nothing (false while the switch is off)
	  :HoldMusic(held, fade?)                      (2026-10-10, loading screen) holds the Music bus silent (true) or
	                                               fades it back (false) over `fade` s; the join's loading screen
	                                               holds the lobby track until it reveals the lobby (LoadingController)
	  :HoldMaster(held, fade?)                     (2026-11-02, FinalSettings: Mute In Background) holds the Master bus
	                                               silent (true) or fades it back (false) over `fade` s; the
	                                               MuteInBackground setting drives it from the window's focus
	  :SetWindowFocused(focused, fade?)            (2026-11-02) the window's focus (WindowFocused / WindowFocusReleased)
	  :IsCueMuted(cue): boolean                    (2026-11-02) true while a setting silences the cue (Hit Sounds)
	(2026-11-02, FinalSettings; reference/final_settings/build/systems) HitSounds off keeps the hit-marker family
	(HitMarker, Headshot, HitImmune: the CombatFeedback ticks) silent in :Play (trace "HitSoundsOff"); MuteInBackground
	on holds Master silent while the window is in the background (WindowFocusReleased) and fades it back on WindowFocused.
	  AudioController.PreloadSounds(samples): { Sound }  (2026-10-12, live audit) the start's sample warm-up
	                                               list: one silent, unparented Sound per distinct sample id
	                                               (spec AudioFX/SamplePreload)
	Studio only: AudioController.DevBridge (BindableFunction) — "Ping", "Stats", "Trace" (entries with Ago and
	At = os.clock()), "ClearTrace", "Play", "SetMusic", "Duck", "Buses", "Routes", "Instances", "VerifyCatalog" (yields;
	loads every sample); (2026-11-02) "Focus" (false = the window went to the background, true = back), "Gates".
	Owner: Chat 19.
]]

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local AudioConfig = require(ReplicatedStorage.Shared.Config.AudioConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)
local SettingsController = require(script.Parent.SettingsController)

local AudioCues = require(script.AudioCues)
local AudioMath = require(script.AudioMath)
local MusicDirector = require(script.MusicDirector)
local Pool = require(script.Pool)
local VoiceAllocator = require(script.VoiceAllocator)

type CueSpec = AudioConfig.CueSpec
type SampleSpec = AudioConfig.SampleSpec
type BusName = AudioConfig.BusName

export type LoopParams = { Volume: number?, Pitch: number?, Position: Vector3? }

export type LoopHandle = {
	Set: (self: LoopHandle, params: LoopParams) -> (),
	Stop: (self: LoopHandle, fade: number?) -> (),
	IsPlaying: (self: LoopHandle) -> boolean,
}

export type Stats = {
	Played: number,
	Dropped: number, -- merged into an earlier play of the same cue (MinGap)
	Culled: number, -- positional plays beyond the cue's audible distance
	Stolen: number, -- voices stopped for a newer one (caps)
	Unknown: number, -- plays of cues that do not exist
	Voices: number, -- busy one-shot voices
	Loops: number, -- busy loops (music included)
	PooledVoices: number, -- every voice instance alive (busy + free)
	Music: string?,
	Duck: number,
	Buses: { [string]: number },
}

type LoopState = {
	Current: number, -- current volume
	Target: number, -- wanted volume
	Rate: number, -- volume units per second
	Stopping: boolean,
}

type Voice = {
	Id: number,
	Cue: string,
	Spec: CueSpec,
	Sample: SampleSpec,
	Sound: Sound,
	Attachment: Attachment?,
	Busy: boolean,
	Serial: number, -- increments on every acquisition (stale loop handles check it)
	EndsAt: number,
	Loop: LoopState?,
	BaseVolume: number, -- Sound.Volume at call volume 1 (loops scale it)
}

type TraceEntry = { Cue: string, At: number, Result: string, Position: Vector3? }

local AudioController = {
	Name = "AudioController",
	Dependencies = { "SettingsController" },
}

local FOLDER_NAME = "InkAudio"
local EMITTER_FOLDER_NAME = "InkAudioEmitters"
local VOICES_2D_NAME = "Voices"
local TRACE_SIZE = 256
local SWEEP_GRACE = 0.25 -- a voice past its expected end by this much is released
local VERIFY_TIMEOUT = 10
local SETTING_KEYS = {
	MasterVolume = true,
	SfxVolume = true,
	MusicVolume = true,
	UiVolume = true,
	WeaponsVolume = true, -- (2026-10-15, InkShot Settings) the Weapons / Movement buses
	MovementVolume = true,
}
-- (2026-10-15) false on this module = every Weapons / Movement cue back on SFX (AudioConfig.SplitBuses)
local SPLIT_ATTRIBUTE = "SplitBuses"
-- (2026-11-02, FinalSettings; reference/final_settings/build/systems) Hit Sounds gates the CombatFeedback ticks; Mute In
-- Background holds Master silent while the window is in the background (fading BACKGROUND_FADE s out and back in)
local HIT_SOUNDS_SETTING = "HitSounds"
local MUTE_SETTING = "MuteInBackground"
local HIT_CUES: { [string]: boolean } = { HitMarker = true, Headshot = true, HitImmune = true }
local BACKGROUND_FADE = 0.2

local CUES = AudioConfig.Cues :: { [string]: CueSpec }
local SAMPLES = AudioConfig.Samples :: { [string]: SampleSpec }
local ALIASES = AudioConfig.Aliases :: { [string]: string }
local MATCH = Keys.MatchAttributes
local ATTR = Keys.CombatantAttributes

local log = Log.new("AudioController")
local maid = Maid.new()
local rng = Random.new()

local started = false
local folder: Folder? = nil
local voices2D: Folder? = nil
local emitterFolder: Folder? = nil
local anchor: BasePart? = nil
local buses: { [string]: SoundGroup } = {}
local pools: { [string]: Pool.Pool<Voice> } = {}
local voicesById: { [number]: Voice } = {}
local busyVoices: { [Voice]: boolean } = {}
-- (audit 2026-11-13, Round 5, client_gameplay#57/#58) switch VoicePriority on this module (read at load; unset = off =
-- today's): the player's own 2D voices are kept (never stolen for another kind of voice), a touch-only device plays at
-- most TOUCH_MAX_VOICES one-shots, and a stolen loop may start again once a voice is free (CanRestartLoop)
local VOICE_PRIORITY = script:GetAttribute("VoicePriority") == true
local TOUCH_MAX_VOICES = 24
local allocator = VoiceAllocator.new({
	MaxVoices = if VOICE_PRIORITY and UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		then math.min(TOUCH_MAX_VOICES, AudioConfig.MaxVoices)
		else AudioConfig.MaxVoices,
	MaxLoops = AudioConfig.MaxLoops,
	DefaultMax = AudioConfig.DefaultMax,
	DefaultMinGap = AudioConfig.DefaultMinGap,
})
local nextVoiceId = 0
local duckState: AudioMath.DuckState? = nil
-- (2026-10-10, loading screen) the Music bus's hold: Gain eases to Target at Rate per second (HoldMusic)
local musicHold = { Gain = 1, Target = 1, Rate = 0 }
-- (2026-11-02, FinalSettings) the Master bus's background hold (HoldMaster) and the window's focus as last reported
local backgroundHold = { Gain = 1, Target = 1, Rate = 0 }
local windowFocused = true
local volumes: AudioMath.VolumeSettings = {
	MasterVolume = 0.8,
	SfxVolume = 0.85,
	MusicVolume = 0.6,
	UiVolume = 0.85,
	WeaponsVolume = 1,
	MovementVolume = 1,
}
local warnedCues: { [string]: boolean } = {}
local scheduled: { [thread]: boolean } = {}
local stats = { Played = 0, Dropped = 0, Culled = 0, Stolen = 0, Unknown = 0 }
local trace: { TraceEntry } = {}
local traceHead = 0
local traceEnabled = RunService:IsStudio()

-- Music / match state.
local musicTrack: string? = nil
local musicVoice: Voice? = nil
local finalStretch = false
local overtime = false
local matchPhase: string? = nil
local respawnTicks: { thread } = {}

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------

local function recordTrace(cue: string, result: string, position: Vector3?)
	if not traceEnabled then
		return
	end
	traceHead = traceHead % TRACE_SIZE + 1
	trace[traceHead] = { Cue = cue, At = os.clock(), Result = result, Position = position }
end

local function listenerPosition(): Vector3?
	local camera = Workspace.CurrentCamera
	return if camera then camera.CFrame.Position else nil
end

local function schedule(delay: number, callback: () -> ())
	local thread: thread
	thread = task.delay(delay, function()
		scheduled[thread] = nil
		callback()
	end)
	scheduled[thread] = true
end

local function cancelScheduled()
	for thread in scheduled do
		pcall(task.cancel, thread)
	end
	table.clear(scheduled)
end

local function localCombatantId(): number?
	local player = Players.LocalPlayer
	local id = if player then player:GetAttribute(Keys.PlayerAttributes.CombatantId) else nil
	return if type(id) == "number" then id else nil
end

local function recordOf(id: number?): Instance?
	if id == nil then
		return nil
	end
	local combatants = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
	return if combatants then combatants:FindFirstChild(tostring(id)) else nil
end

local function teamOf(id: number?): number?
	local record = recordOf(id)
	local team = if record then record:GetAttribute(ATTR.TeamId) else nil
	return if type(team) == "number" then team else nil
end

-- (2026-11-02, FinalSettings) a setting's value, or nil when SettingsController does not know the key
local function settingValue(key: string): any
	local settings = SettingsController :: any
	local ok, value = pcall(settings.GetValue, settings, key)
	return if ok then value else nil
end

------------------------------------------------------------------------------------------------
-- Buses
------------------------------------------------------------------------------------------------

local function refreshBuses()
	local duck = AudioMath.duckGain(duckState, os.clock(), AudioConfig.Duck.Attack, AudioConfig.Duck.Release)
	local result = AudioMath.busVolumes(volumes, AudioConfig.BusGains, duck, AudioConfig.TaperExponent, AudioConfig.NestedBuses)
	-- (2026-11-02, FinalSettings) the background hold silences Master (nested buses: Roblox multiplies down the tree) or,
	-- with flat buses, every bus
	local hold = backgroundHold.Gain
	for name, group in buses do
		local value = (result :: any)[name]
		if type(value) == "number" then
			local gain = if name == "Master" or AudioConfig.NestedBuses ~= true then hold else 1
			group.Volume = (if name == "Music" then value * musicHold.Gain else value) * gain
		end
	end
end

local function readVolumes()
	local settings = SettingsController :: any
	for key in SETTING_KEYS do
		local ok, value = pcall(settings.GetValue, settings, key)
		if ok and type(value) == "number" then
			(volumes :: any)[key] = value
		end
	end
	refreshBuses()
end

local function buildInstances()
	local root = Instance.new("Folder")
	root.Name = FOLDER_NAME
	local master = Instance.new("SoundGroup")
	master.Name = "Master"
	master.Parent = root
	buses.Master = master
	for _, name in { "SFX", "UI", "Music", "Weapons", "Movement" } do
		local group = Instance.new("SoundGroup")
		group.Name = name
		group.Parent = if AudioConfig.NestedBuses then master else root
		buses[name] = group
	end
	-- Gentle glue on the effects bus so a burst of splats never clips. (2026-10-15) The Weapons and
	-- Movement buses split off it get the same glue each.
	for _, name in { "SFX", "Weapons", "Movement" } do
		local glue = Instance.new("CompressorSoundEffect")
		glue.Name = "Glue"
		glue.Threshold = -14
		glue.Ratio = 3
		glue.Attack = 0.01
		glue.Release = 0.15
		glue.GainMakeup = 0
		glue.Parent = buses[name]
	end
	local list = Instance.new("Folder")
	list.Name = VOICES_2D_NAME
	list.Parent = root
	voices2D = list
	root.Parent = SoundService
	folder = root

	local emitters = Instance.new("Folder")
	emitters.Name = EMITTER_FOLDER_NAME
	local part = Instance.new("Part")
	part.Name = "Anchor"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	part.CFrame = CFrame.identity
	part.Parent = emitters
	emitters.Parent = Workspace
	emitterFolder = emitters
	anchor = part

	maid:Add(root)
	maid:Add(emitters)
end

------------------------------------------------------------------------------------------------
-- Voices
------------------------------------------------------------------------------------------------

-- (2026-10-15, InkShot Settings) The bus a cue's voices play on: Weapons / Movement, or the bus they fall
-- back to (SFX) while this module's SplitBuses attribute is false (AudioConfig.SplitBuses).
local function busOf(spec: CueSpec): SoundGroup?
	local split = script:GetAttribute(SPLIT_ATTRIBUTE) ~= false
	return buses[AudioMath.busFor(spec.Bus, split, AudioConfig.SplitBuses)]
end

-- (2026-10-15) Moves every pooled voice to the bus busOf picks now (the SplitBuses attribute changed).
local function rerouteVoices()
	for _, voice in voicesById do
		voice.Sound.SoundGroup = busOf(voice.Spec)
	end
end

local releaseVoice: (voice: Voice) -> ()

local function newVoice(cue: string, spec: CueSpec, sample: SampleSpec): Voice
	nextVoiceId += 1
	local sound = Instance.new("Sound")
	sound.Name = cue
	sound.SoundId = sample.Id
	sound.Volume = 0
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = spec.RollOffMin or AudioConfig.RollOff.Min
	sound.RollOffMaxDistance = spec.RollOffMax or AudioConfig.RollOff.Max
	sound.SoundGroup = busOf(spec)
	if sample.Start ~= nil or sample.Length ~= nil then
		local start = sample.Start or 0
		sound.PlaybackRegionsEnabled = true
		sound.PlaybackRegion = NumberRange.new(start, start + (sample.Length or 60))
		sound.LoopRegion = sound.PlaybackRegion
	end
	sound.Parent = voices2D
	local voice: Voice = {
		Id = nextVoiceId,
		Cue = cue,
		Spec = spec,
		Sample = sample,
		Sound = sound,
		Attachment = nil,
		Busy = false,
		Serial = 0,
		EndsAt = 0,
		Loop = nil,
		BaseVolume = 0,
	}
	voicesById[voice.Id] = voice
	sound.Ended:Connect(function()
		if voice.Busy and voice.Loop == nil then
			allocator:Remove(voice.Id)
			releaseVoice(voice)
		end
	end)
	return voice
end

local function resetVoice(voice: Voice)
	voice.Busy = false
	voice.Loop = nil
	busyVoices[voice] = nil
	local sound = voice.Sound
	if sound.Parent ~= nil then
		sound:Stop()
		sound.Looped = false
		sound.Volume = 0
		if sound.Parent ~= voices2D then
			sound.Parent = voices2D
		end
	end
end

local function destroyVoice(voice: Voice)
	voicesById[voice.Id] = nil
	busyVoices[voice] = nil
	voice.Sound:Destroy()
	local attachment = voice.Attachment
	if attachment then
		attachment:Destroy()
	end
end

local function poolFor(cue: string, spec: CueSpec, sample: SampleSpec): Pool.Pool<Voice>
	local pool = pools[cue]
	if pool == nil then
		local created = Pool.new(function(): Voice
			return newVoice(cue, spec, sample)
		end, resetVoice, destroyVoice, math.max(1, spec.Max))
		pools[cue] = created
		return created
	end
	return pool
end

releaseVoice = function(voice: Voice)
	local pool = pools[voice.Cue]
	if pool then
		pool:Release(voice)
	else
		resetVoice(voice)
	end
end

local function stopVoiceById(id: number)
	local voice = voicesById[id]
	if voice and voice.Busy then
		stats.Stolen += 1
		releaseVoice(voice)
		if voice == musicVoice then
			musicVoice = nil
		end
	end
end

local function place(voice: Voice, position: Vector3?)
	local sound = voice.Sound
	if position == nil then
		if sound.Parent ~= voices2D then
			sound.Parent = voices2D
		end
		return
	end
	local attachment = voice.Attachment
	if attachment == nil then
		local created = Instance.new("Attachment")
		created.Name = voice.Cue
		created.Parent = anchor
		attachment = created
		voice.Attachment = created
	end
	(attachment :: Attachment).WorldPosition = position
	if sound.Parent ~= attachment then
		sound.Parent = attachment
	end
end

local function sampleLength(voice: Voice): number
	local sample = voice.Sample
	if sample.Length ~= nil then
		return sample.Length
	end
	local length = voice.Sound.TimeLength
	if length > 0 then
		return math.max(0.05, length - (sample.Start or 0))
	end
	return AudioConfig.UnknownLength
end

type Resolved = { Cue: string, Spec: CueSpec, Sample: SampleSpec }

-- A cue name (or an INKWAVE alias of one) -> its canonical name, spec and sample.
local function resolve(name: string): Resolved?
	local cue = ALIASES[name] or name
	local spec = CUES[cue]
	if spec == nil then
		stats.Unknown += 1
		if not warnedCues[cue] then
			warnedCues[cue] = true
			log:Warn("unknown cue %q (see Shared/Config/AudioConfig)", cue)
		end
		return nil
	end
	local sample = SAMPLES[spec.Sample]
	if sample == nil or sample.Id == "" then
		if not warnedCues[cue] then
			warnedCues[cue] = true
			log:Warn("cue %q has no sample %q", cue, spec.Sample)
		end
		return nil
	end
	return { Cue = cue, Spec = spec, Sample = sample }
end

local function audible(spec: CueSpec, position: Vector3?): boolean
	if position == nil then
		return true
	end
	local listener = listenerPosition()
	if listener == nil then
		return true
	end
	local maxDistance = spec.RollOffMax or AudioConfig.RollOff.Max
	return (position - listener).Magnitude <= maxDistance
end

local function playNow(cue: string, resolved: Resolved, position: Vector3?, volume: number?, pitch: number?): boolean
	if not started then
		return false
	end
	local spec = resolved.Spec
	if not audible(spec, position) then
		stats.Culled += 1
		recordTrace(cue, "Culled", position)
		return false
	end
	local now = os.clock()
	local keep = VOICE_PRIORITY and position == nil -- (cg#57) the player's own 2D voice (nil = off)
	local admission = allocator:Admit(cue, spec, now, false, keep)
	if not admission.Allowed then
		stats.Dropped += 1
		recordTrace(cue, "Dropped", position)
		return false
	end
	for _, id in admission.Stolen do
		stopVoiceById(id)
	end
	local voice = poolFor(cue, spec, resolved.Sample):Acquire()
	voice.Busy = true
	voice.Serial += 1
	voice.Loop = nil
	busyVoices[voice] = true
	local sound = voice.Sound
	sound.Looped = false
	sound.Volume = AudioMath.voiceVolume(spec.Gain, resolved.Sample.Volume, volume, AudioConfig.OutputGain)
	sound.PlaybackSpeed = AudioMath.pitch(spec.Pitch or 1, pitch, spec.Jitter, rng:NextNumber())
	place(voice, position)
	sound.TimePosition = resolved.Sample.Start or 0
	sound:Play()
	voice.EndsAt = now + sampleLength(voice) / math.max(0.05, sound.PlaybackSpeed)
	allocator:Add(voice.Id, cue, now, false, keep)
	stats.Played += 1
	recordTrace(cue, "Played", position)
	return true
end

------------------------------------------------------------------------------------------------
-- Loops
------------------------------------------------------------------------------------------------

local LoopHandleMethods = {}
LoopHandleMethods.__index = LoopHandleMethods

type HandleState = { _voice: Voice?, _serial: number, _cue: string, _volume: number }

local function liveVoice(handle: HandleState): Voice?
	local voice = handle._voice
	if voice == nil or not voice.Busy or voice.Serial ~= handle._serial or voice.Loop == nil then
		return nil
	end
	return voice
end

function LoopHandleMethods.Set(self: HandleState, params: LoopParams)
	if type(params) ~= "table" then
		error("LoopHandle:Set: params must be a table", 2)
	end
	local voice = liveVoice(self)
	if voice == nil then
		return
	end
	local loopState = voice.Loop :: LoopState
	if type(params.Volume) == "number" and params.Volume == params.Volume then
		self._volume = math.max(0, params.Volume)
		if not loopState.Stopping then
			loopState.Target = voice.BaseVolume * self._volume
		end
	end
	if type(params.Pitch) == "number" and params.Pitch == params.Pitch then
		voice.Sound.PlaybackSpeed = math.clamp(params.Pitch * (voice.Spec.Pitch or 1), 0.05, 10)
	end
	if typeof(params.Position) == "Vector3" then
		place(voice, params.Position)
	end
end

function LoopHandleMethods.Stop(self: HandleState, fade: number?)
	local voice = liveVoice(self)
	if voice == nil then
		return
	end
	local loopState = voice.Loop :: LoopState
	loopState.Stopping = true
	loopState.Target = 0
	local seconds = if type(fade) == "number" and fade == fade then math.max(0.01, fade) else AudioConfig.LoopFadeOut
	loopState.Rate = math.max(loopState.Current, 1e-3) / seconds
end

function LoopHandleMethods.IsPlaying(self: HandleState): boolean
	local voice = liveVoice(self)
	return voice ~= nil and not (voice.Loop :: LoopState).Stopping
end

local DEAD_HANDLE: LoopHandle = setmetatable({ _voice = nil, _serial = -1, _cue = "", _volume = 0 }, LoopHandleMethods) :: any

local function startLoopNow(cue: string, resolved: Resolved, position: Vector3?, volume: number?, pitch: number?, fade: number?): (LoopHandle, Voice?)
	if not started then
		return DEAD_HANDLE, nil
	end
	local spec = resolved.Spec
	local now = os.clock()
	local keep = VOICE_PRIORITY and position == nil -- (cg#57) the player's own 2D loop (false = off)
	local admission = allocator:Admit(cue, spec, now, true, keep)
	for _, id in admission.Stolen do
		stopVoiceById(id)
	end
	local voice = poolFor(cue, spec, resolved.Sample):Acquire()
	voice.Busy = true
	voice.Serial += 1
	busyVoices[voice] = true
	local sound = voice.Sound
	voice.BaseVolume = AudioMath.voiceVolume(spec.Gain, resolved.Sample.Volume, 1, AudioConfig.OutputGain)
	local callVolume = if type(volume) == "number" and volume == volume then math.max(0, volume) else 1
	local seconds = if type(fade) == "number" and fade == fade then math.max(0.01, fade) else AudioConfig.LoopFadeIn
	local target = voice.BaseVolume * callVolume
	voice.Loop = { Current = 0, Target = target, Rate = math.max(target, 1e-3) / seconds, Stopping = false }
	sound.Looped = true
	sound.Volume = 0
	sound.PlaybackSpeed = math.clamp((spec.Pitch or 1) * (if type(pitch) == "number" then pitch else 1), 0.05, 10)
	place(voice, position)
	sound.TimePosition = resolved.Sample.Start or 0
	sound:Play()
	voice.EndsAt = math.huge
	allocator:Add(voice.Id, cue, now, true, keep)
	stats.Played += 1
	recordTrace(cue, "Loop", position)
	local handle = setmetatable({ _voice = voice, _serial = voice.Serial, _cue = cue, _volume = callVolume }, LoopHandleMethods)
	return handle :: any, voice
end

------------------------------------------------------------------------------------------------
-- Frame update: loop fades, music duck, voice sweep
------------------------------------------------------------------------------------------------

local function step(dt: number)
	local now = os.clock()
	for voice in busyVoices do
		local loopState = voice.Loop
		if loopState then
			local delta = loopState.Rate * dt
			if loopState.Current < loopState.Target then
				loopState.Current = math.min(loopState.Target, loopState.Current + delta)
			elseif loopState.Current > loopState.Target then
				loopState.Current = math.max(loopState.Target, loopState.Current - delta)
			end
			voice.Sound.Volume = loopState.Current
			if loopState.Stopping and loopState.Current <= 1e-4 then
				allocator:Remove(voice.Id)
				if voice == musicVoice then
					musicVoice = nil
				end
				releaseVoice(voice)
			end
		elseif now > voice.EndsAt + SWEEP_GRACE and not voice.Sound.IsPlaying then
			allocator:Remove(voice.Id)
			releaseVoice(voice)
		elseif now > voice.EndsAt + AudioConfig.UnknownLength then
			-- still playing long after its expected end (length was unknown): stop it
			allocator:Remove(voice.Id)
			releaseVoice(voice)
		end
	end
	if musicHold.Gain ~= musicHold.Target then
		-- (2026-10-10, loading screen) the music hold eases in / out
		local delta = musicHold.Rate * dt
		musicHold.Gain = if musicHold.Gain < musicHold.Target
			then math.min(musicHold.Target, musicHold.Gain + delta)
			else math.max(musicHold.Target, musicHold.Gain - delta)
		if duckState == nil then
			refreshBuses()
		end
	end
	if backgroundHold.Gain ~= backgroundHold.Target then
		-- (2026-11-02, FinalSettings) the background mute eases out / back in
		local delta = backgroundHold.Rate * dt
		backgroundHold.Gain = if backgroundHold.Gain < backgroundHold.Target
			then math.min(backgroundHold.Target, backgroundHold.Gain + delta)
			else math.max(backgroundHold.Target, backgroundHold.Gain - delta)
		if duckState == nil then
			refreshBuses()
		end
	end
	if duckState ~= nil then
		refreshBuses()
		if AudioMath.duckFinished(duckState, now, AudioConfig.Duck.Release) then
			duckState = nil
			refreshBuses()
		end
	end
end

------------------------------------------------------------------------------------------------
-- Public API
------------------------------------------------------------------------------------------------

local function checkCall(method: string, cue: any, position: any, data: any)
	if type(cue) ~= "string" then
		error(string.format("AudioController:%s: cue must be a string (got %s)", method, typeof(cue)), 3)
	end
	if position ~= nil and typeof(position) ~= "Vector3" then
		error(string.format("AudioController:%s: position must be a Vector3 or nil (got %s)", method, typeof(position)), 3)
	end
	if position ~= nil and (position.X ~= position.X or position.Y ~= position.Y or position.Z ~= position.Z) then
		error(string.format("AudioController:%s: position must be finite", method), 3)
	end
	if data ~= nil and type(data) ~= "table" then
		error(string.format("AudioController:%s: data must be a table or nil (got %s)", method, typeof(data)), 3)
	end
end

local function numberField(data: { [string]: any }?, key: string): number?
	local value = if data then data[key] else nil
	if type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge then
		return value
	end
	return nil
end

--[[
	Plays a one-shot cue. `position` nil = interface / own sound (not positional); a Vector3 plays it
	in the world. data: Volume (x cue gain), Pitch (x cue pitch), Delay (seconds). Returns false when
	the cue is unknown, merged (MinGap), inaudible (too far) or the controller is not running.
]]
function AudioController:Play(cue: string, position: Vector3?, data: { [string]: any }?): boolean
	checkCall("Play", cue, position, data)
	local resolved = resolve(cue)
	if resolved == nil then
		recordTrace(cue, "Unknown", position)
		return false
	end
	local canonical = resolved.Cue
	-- (2026-11-02, FinalSettings) Hit Sounds off: the hit-marker family stays silent
	if AudioController:IsCueMuted(canonical) then
		recordTrace(canonical, "HitSoundsOff", position)
		return false
	end
	local volume = numberField(data, "Volume")
	local pitch = numberField(data, "Pitch")
	local delay = numberField(data, "Delay")
	if delay ~= nil and delay > 0 then
		schedule(delay, function()
			playNow(canonical, resolved, position, volume, pitch)
		end)
		return started
	end
	return playNow(canonical, resolved, position, volume, pitch)
end

-- Starts a looped cue (fades in). The handle follows Set({ Volume, Pitch, Position }) and Stop(fade).
function AudioController:StartLoop(cue: string, position: Vector3?, data: { [string]: any }?): LoopHandle
	checkCall("StartLoop", cue, position, data)
	local resolved = resolve(cue)
	if resolved == nil then
		return DEAD_HANDLE
	end
	local handle =
		startLoopNow(resolved.Cue, resolved, position, numberField(data, "Volume"), numberField(data, "Pitch"), numberField(data, "Fade"))
	return handle
end

-- Crossfades to a music track cue (nil = silence).
function AudioController:SetMusic(track: string?, fade: number?)
	if track ~= nil and type(track) ~= "string" then
		error("AudioController:SetMusic: track must be a string or nil", 2)
	end
	if track == musicTrack and (track == nil or musicVoice ~= nil) then
		return
	end
	local seconds = if type(fade) == "number" and fade == fade then math.max(0.01, fade) else AudioConfig.MusicFade
	local old = musicVoice
	if old and old.Loop then
		local loopState = old.Loop :: LoopState
		loopState.Stopping = true
		loopState.Target = 0
		loopState.Rate = math.max(loopState.Current, 1e-3) / seconds
	end
	musicVoice = nil
	musicTrack = track
	if track == nil then
		return
	end
	local resolved = resolve(track)
	if resolved == nil then
		return
	end
	local _, voice = startLoopNow(resolved.Cue, resolved, nil, 1, 1, seconds)
	musicVoice = voice
end

-- Lowers the music bus by `amount` (0..1) for `seconds` (INKWAVE duck; overlapping ducks combine).
function AudioController:Duck(amount: number, seconds: number)
	if type(amount) ~= "number" or type(seconds) ~= "number" or amount ~= amount or seconds ~= seconds then
		error("AudioController:Duck: amount and seconds must be numbers", 2)
	end
	duckState = AudioMath.duck(duckState, os.clock(), amount, seconds, AudioConfig.Duck.Attack, AudioConfig.Duck.Release)
	refreshBuses()
end

-- (2026-10-10, loading screen) Holds the Music bus silent (true) or fades it back (false) over `fade` s (0 = at once).
function AudioController:HoldMusic(held: boolean, fade: number?)
	local seconds = if type(fade) == "number" and fade == fade then math.max(0, fade) else 0
	musicHold.Target = if held then 0 else 1
	if seconds <= 0 then
		musicHold.Gain = musicHold.Target
		musicHold.Rate = 0
	else
		musicHold.Rate = 1 / seconds
	end
	refreshBuses()
end

-- (2026-11-02, FinalSettings: Mute In Background) Holds the Master bus silent (true) or fades it back (false) over
-- `fade` s (0 = at once); the MuteInBackground setting drives it from the window's focus.
function AudioController:HoldMaster(held: boolean, fade: number?)
	local seconds = if type(fade) == "number" and fade == fade then math.max(0, fade) else 0
	backgroundHold.Target = if held then 0 else 1
	if seconds <= 0 then
		backgroundHold.Gain = backgroundHold.Target
		backgroundHold.Rate = 0
	else
		backgroundHold.Rate = 1 / seconds
	end
	refreshBuses()
end

-- (2026-11-02) Master is held while MuteInBackground is on and the window is in the background.
local function applyBackgroundMute(fade: number?)
	AudioController:HoldMaster(settingValue(MUTE_SETTING) == true and not windowFocused, fade or BACKGROUND_FADE)
end

-- (2026-11-02, FinalSettings) The window's focus as UserInputService reports it (WindowFocused = true,
-- WindowFocusReleased = false); Master fades over `fade` s (default BACKGROUND_FADE).
function AudioController:SetWindowFocused(focused: boolean, fade: number?)
	windowFocused = focused ~= false
	applyBackgroundMute(fade)
end

-- (2026-11-02, FinalSettings) True while a setting silences `cue` (Hit Sounds off: the hit-marker family).
function AudioController:IsCueMuted(cue: string): boolean
	local canonical = ALIASES[cue] or cue
	return HIT_CUES[canonical] == true and settingValue(HIT_SOUNDS_SETTING) == false
end

function AudioController:StopAll(fade: number?)
	cancelScheduled()
	for voice in busyVoices do
		if voice.Loop then
			local loopState = voice.Loop :: LoopState
			loopState.Stopping = true
			loopState.Target = 0
			loopState.Rate = math.max(loopState.Current, 1e-3) / math.max(0.01, fade or AudioConfig.LoopFadeOut)
		else
			allocator:Remove(voice.Id)
			releaseVoice(voice)
		end
	end
	musicVoice = nil
	musicTrack = nil
end

--[[
	(Chat 43) Stops the playing one-shots of `cue` (an alias works too) with a short fade (default
	LoopFadeOut; the voices fade out like loops and are released). Returns how many were stopped. Used by
	the round end when the results go away mid-drumroll.
]]
function AudioController:StopCue(cue: string, fade: number?): number
	if type(cue) ~= "string" then
		error("AudioController:StopCue: cue must be a string", 2)
	end
	local canonical = ALIASES[cue] or cue
	local seconds = if type(fade) == "number" and fade == fade then math.max(0.01, fade) else AudioConfig.LoopFadeOut
	local stopped = 0
	for voice in busyVoices do
		if voice.Cue == canonical and voice.Loop == nil then
			local volume = voice.Sound.Volume
			voice.Loop = { Current = volume, Target = 0, Rate = math.max(volume, 1e-3) / seconds, Stopping = true }
			stopped += 1
		end
	end
	if stopped > 0 then
		recordTrace(canonical, "Stopped", nil)
	end
	return stopped
end

function AudioController:HasCue(cue: string): boolean
	return CUES[ALIASES[cue] or cue] ~= nil
end

-- (audit 2026-11-13, Round 5, client_gameplay#58) Whether a loop of `cue` that another voice took may start again now:
-- the switch VoicePriority is on and a new one would steal nothing (so two chargers never steal back and forth).
function AudioController:CanRestartLoop(cue: string): boolean
	if not VOICE_PRIORITY then
		return false
	end
	local name = ALIASES[cue] or cue
	local spec = CUES[name]
	return spec ~= nil and allocator:HasRoom(name, spec, true)
end

function AudioController:GetStats(): Stats
	local voicesBusy, loopsBusy, total = 0, 0, 0
	for voice in busyVoices do
		if voice.Loop then
			loopsBusy += 1
		else
			voicesBusy += 1
		end
	end
	for _ in voicesById do
		total += 1
	end
	local busVolumes: { [string]: number } = {}
	for name, group in buses do
		busVolumes[name] = group.Volume
	end
	return {
		Played = stats.Played,
		Dropped = stats.Dropped,
		Culled = stats.Culled,
		Stolen = stats.Stolen,
		Unknown = stats.Unknown,
		Voices = voicesBusy,
		Loops = loopsBusy,
		PooledVoices = total,
		Music = musicTrack,
		Duck = AudioMath.duckGain(duckState, os.clock(), AudioConfig.Duck.Attack, AudioConfig.Duck.Release),
		Buses = busVolumes,
	}
end

------------------------------------------------------------------------------------------------
-- Event audio (server messages)
------------------------------------------------------------------------------------------------

local function play(cue: string, volume: number?, pitch: number?)
	AudioController:Play(cue, nil, { Volume = volume, Pitch = pitch })
end

-- (Chat 39) wave H: the local player waits in the rotation's lobby (Player attribute Deployed == false;
-- nil / true = in the round or the classic flow).
local function inLobby(): boolean
	local player = Players.LocalPlayer
	return player ~= nil and player:GetAttribute(Keys.PlayerAttributes.Deployed) == false
end

local function updateMusic()
	AudioController:SetMusic(MusicDirector.trackFor(matchPhase, finalStretch, overtime, inLobby()))
end

local function onMatchState(payload: any)
	if type(payload) ~= "table" or type(payload.Phase) ~= "string" then
		return
	end
	local phase = payload.Phase
	if phase == "Loading" or phase == "Intro" or phase == "Waiting" or phase == "Lobby" then
		finalStretch = false
	end
	overtime = payload.Overtime == true
	local previous = matchPhase
	matchPhase = phase
	if phase == "Ended" and previous ~= "Ended" then
		AudioController:SetMusic(nil, AudioConfig.MusicStopFade)
		return
	end
	updateMusic() -- (Chat 39) a lobby player keeps the lobby track through the round's phases
end

local function onNotify(payload: any)
	if type(payload) ~= "table" or type(payload.Data) ~= "table" then
		return
	end
	if payload.Kind == "Banner" then
		local banner = AudioCues.banner(payload.Data.Id)
		if banner then
			play(banner.Cue, banner.Volume, banner.Pitch)
		end
		return
	end
	if payload.Kind ~= "Callout" then
		return
	end
	local id = payload.Data.Id
	local feedback = AudioCues.callout(id, payload.Data.Value)
	if feedback then
		play(feedback.Cue, feedback.Volume, feedback.Pitch)
	end
	if id == "OneMinuteLeft" or id == "Overtime" then
		finalStretch = true
		updateMusic()
	end
end

--[[
	(Chat 43) The results stingers (drumroll, reveal hit, victory / defeat / draw jingle, XP ticks) are no
	longer scheduled here from MatchResults: the HUD's round-end sequence (UIController MatchHud/RoundEnd on
	Models/ResultsTimeline) plays them through :Play from the frames that show their beats, so the drums
	follow what is on screen (they used to roll over a results board that was already complete).
]]

local function onCombatFeedback(payload: any)
	local feedback = AudioCues.combatFeedback(payload)
	if feedback then
		play(feedback.Cue, feedback.Volume, feedback.Pitch)
	end
end

local function onDamageTaken(payload: any)
	local feedback = AudioCues.damageTaken(payload)
	if feedback then
		play(feedback.Cue, feedback.Volume, feedback.Pitch)
	end
end

local function onEliminated(payload: any)
	if type(payload) ~= "table" or type(payload.VictimId) ~= "number" then
		return
	end
	if inLobby() then
		return -- (Chat 43) a player waiting in the lobby is not in the round: no splat / ally-down stingers
	end
	local localId = localCombatantId()
	local result = AudioCues.elimination(payload, localId, teamOf(localId), teamOf(payload.VictimId))
	if result == nil then
		return
	end
	play(result.Cue, result.Volume)
	if result.Duck then
		AudioController:Duck(AudioCues.DuckAmount, AudioCues.DuckSeconds)
	end
end

-- Death screen ticks at 3-2-1 before RespawnAt (INKWAVE hud.js:384) while the local combatant is dead.
-- (2026-10-11, respawn grace) With the death screen's countdown: before RespawnReadyAt (RESPAWN NOW turns ready);
-- the automatic respawn (RespawnAt) comes PlayerConfig.Respawn.RespawnNow.AutoGrace s later for a player.
local function cancelRespawnTicks()
	for _, thread in respawnTicks do
		pcall(task.cancel, thread)
	end
	table.clear(respawnTicks)
end

local function refreshRespawnTicks()
	cancelRespawnTicks()
	local record = recordOf(localCombatantId())
	if record == nil or record:GetAttribute(ATTR.Alive) ~= false then
		return
	end
	local readyAt = record:GetAttribute(ATTR.RespawnReadyAt)
	if type(readyAt) ~= "number" then
		readyAt = record:GetAttribute(ATTR.RespawnAt) -- (no grace: an older server)
	end
	local delays = AudioCues.respawnTickDelays(readyAt, Workspace:GetServerTimeNow())
	for _, delay in delays do
		table.insert(
			respawnTicks,
			task.delay(delay, function()
				play("CountdownTick", AudioCues.RespawnTickVolume)
			end)
		)
	end
end

local recordMaid = Maid.new()
local watchedRecord: Instance? = nil

local function watchLocalRecord()
	local record = recordOf(localCombatantId())
	if record == watchedRecord then
		return
	end
	recordMaid:Cleanup()
	cancelRespawnTicks()
	watchedRecord = record
	if record == nil then
		return
	end
	recordMaid:Add(record:GetAttributeChangedSignal(ATTR.Alive):Connect(refreshRespawnTicks))
	recordMaid:Add(record:GetAttributeChangedSignal(ATTR.RespawnAt):Connect(refreshRespawnTicks))
	recordMaid:Add(record:GetAttributeChangedSignal(ATTR.RespawnReadyAt):Connect(refreshRespawnTicks)) -- (2026-10-11)
	refreshRespawnTicks()
end

local function connectNet()
	local function on(name: string, handler: (any) -> ())
		local ok, connection = pcall(Net.Client.On, name, handler)
		if ok then
			maid:Add(connection)
		else
			log:Warn("cannot listen to %s: %s", name, tostring(connection))
		end
	end
	on("MatchStateChanged", onMatchState)
	on("Notify", onNotify)
	on("CombatFeedback", onCombatFeedback)
	on("DamageTaken", onDamageTaken)
	on("CombatantEliminated", onEliminated)
end

------------------------------------------------------------------------------------------------
-- Studio DevBridge
------------------------------------------------------------------------------------------------

local function countInstances(): number
	local n = 0
	for _, root in { folder, emitterFolder } do
		if root then
			n += #(root :: Instance):GetDescendants() + 1
		end
	end
	return n
end

local function verifyCatalog(): { { [string]: any } }
	local report: { { [string]: any } } = {}
	local pending = 0
	for name, sample in SAMPLES do
		pending += 1
		task.spawn(function()
			local sound = Instance.new("Sound")
			sound.Name = "Verify_" .. name
			sound.SoundId = sample.Id
			sound.Volume = 0
			sound.Parent = voices2D
			local deadline = os.clock() + VERIFY_TIMEOUT
			while not sound.IsLoaded and os.clock() < deadline do
				task.wait(0.05)
			end
			table.insert(report, {
				Sample = name,
				Id = sample.Id,
				Name = sample.Name,
				Creator = sample.Creator,
				Loaded = sound.IsLoaded,
				TimeLength = sound.TimeLength,
			})
			sound:Destroy()
			pending -= 1
		end)
	end
	local deadline = os.clock() + VERIFY_TIMEOUT + 2
	while pending > 0 and os.clock() < deadline do
		task.wait(0.05)
	end
	table.sort(report, function(a, b)
		return a.Sample < b.Sample
	end)
	return report
end

--[[
	(2026-10-12, live audit) One silent, unparented Sound per distinct sample id, for the start's
	ContentProvider:PreloadAsync. Given bare "rbxassetid://" strings PreloadAsync can't tell they are audio:
	it fetched every sample as an image (AssetDelivery 403 IncorrectAssetType, one error per sample per boot,
	the built-in rbxasset impact_water.mp3 too) and the first play of each cue still loaded late. Given a Sound
	it reads SoundId and caches the audio. The caller destroys them; they are never parented or played.
]]
function AudioController.PreloadSounds(samples: { [string]: SampleSpec }): { Sound }
	local sounds: { Sound } = {}
	local seen: { [string]: boolean } = {}
	for name, sample in samples do
		local id = sample.Id
		if type(id) == "string" and id ~= "" and not seen[id] then
			seen[id] = true
			local sound = Instance.new("Sound")
			sound.Name = "Preload_" .. name
			sound.SoundId = id
			sound.Volume = 0
			table.insert(sounds, sound)
		end
	end
	return sounds
end

local function installDevBridge()
	if not RunService:IsStudio() then
		return
	end
	local existing = script:FindFirstChild(Keys.Instances.DevBridge)
	if existing then
		existing:Destroy()
	end
	local bridge = Instance.new("BindableFunction")
	bridge.Name = Keys.Instances.DevBridge
	bridge.OnInvoke = function(command: string, a: any, b: any, c: any): any
		if command == "Ping" then
			return "pong"
		elseif command == "Stats" then
			local result = AudioController:GetStats() :: any
			result.Instances = countInstances()
			return result
		elseif command == "Instances" then
			return countInstances()
		elseif command == "Trace" then
			-- entries newer than `a` seconds ago (default all), oldest first; (Chat 43) At = os.clock() of the
			-- play (the same clock as UIController's round-end log)
			local now = os.clock()
			local window = if type(a) == "number" then a else math.huge
			local list = {}
			for _, entry in trace do
				if now - entry.At <= window then
					table.insert(list, { Cue = entry.Cue, Ago = now - entry.At, At = entry.At, Result = entry.Result, Position = entry.Position })
				end
			end
			table.sort(list, function(x, y)
				return x.Ago > y.Ago
			end)
			return list
		elseif command == "ClearTrace" then
			table.clear(trace)
			traceHead = 0
			return true
		elseif command == "Play" then
			return AudioController:Play(a, b, c)
		elseif command == "SetMusic" then
			AudioController:SetMusic(a, b)
			return true
		elseif command == "Duck" then
			AudioController:Duck(a, b)
			return true
		elseif command == "Buses" then
			local result = {}
			for name, group in buses do
				result[name] = group.Volume
			end
			return result
		elseif command == "Routes" then
			-- (2026-10-15) cue -> the SoundGroup its voices play on now (the SplitBuses switch)
			local result = {}
			for name, spec in CUES do
				local group = busOf(spec)
				result[name] = if group then group.Name else "?"
			end
			return result
		elseif command == "VerifyCatalog" then
			return verifyCatalog()
		elseif command == "Focus" then
			-- (2026-11-02, FinalSettings) as WindowFocused (true) / WindowFocusReleased (false) report it
			AudioController:SetWindowFocused(a ~= false)
			return backgroundHold.Target
		elseif command == "Gates" then
			return {
				HitSounds = settingValue(HIT_SOUNDS_SETTING),
				MuteInBackground = settingValue(MUTE_SETTING),
				WindowFocused = windowFocused,
				BackgroundHold = backgroundHold.Gain,
			}
		end
		error("AudioController.DevBridge: unknown command " .. tostring(command), 2)
	end
	bridge.Parent = script
	maid:Add(bridge)
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

function AudioController:Init()
	buildInstances()
end

function AudioController:Start()
	started = true
	readVolumes()
	local settings = SettingsController :: any
	local changed = settings.Changed
	if type(changed) == "table" and type(changed.Connect) == "function" then
		maid:Add(changed:Connect(function(key: string, value: any)
			if SETTING_KEYS[key] and type(value) == "number" then
				(volumes :: any)[key] = value
				refreshBuses()
			elseif key == MUTE_SETTING then
				applyBackgroundMute() -- (2026-11-02, FinalSettings)
			end
		end))
	end
	-- (2026-10-15) the SplitBuses rollback switch applies live (pooled voices move bus)
	maid:Add(script:GetAttributeChangedSignal(SPLIT_ATTRIBUTE):Connect(rerouteVoices))
	-- (2026-11-02, FinalSettings) Mute In Background follows the window's focus
	maid:Add(UserInputService.WindowFocusReleased:Connect(function()
		AudioController:SetWindowFocused(false)
	end))
	maid:Add(UserInputService.WindowFocused:Connect(function()
		AudioController:SetWindowFocused(true)
	end))
	maid:Add(RunService.Heartbeat:Connect(PerfProbe.Wrap("AudioController", step)))
	connectNet()

	-- Late join: pick the music of the phase already running.
	local phase = ReplicatedStorage:GetAttribute(MATCH.MatchPhase)
	if type(phase) == "string" then
		matchPhase = phase
		updateMusic()
	end
	maid:Add(ReplicatedStorage:GetAttributeChangedSignal(MATCH.MatchPhase):Connect(function()
		local value = ReplicatedStorage:GetAttribute(MATCH.MatchPhase)
		if type(value) == "string" and value ~= matchPhase then
			onMatchState({ Phase = value, Overtime = overtime })
		end
	end))

	local player = Players.LocalPlayer
	if player then
		maid:Add(player:GetAttributeChangedSignal(Keys.PlayerAttributes.CombatantId):Connect(watchLocalRecord))
		-- (Chat 39) lobby <-> round: the lobby track while not deployed (MusicDirector.trackFor)
		maid:Add(player:GetAttributeChangedSignal(Keys.PlayerAttributes.Deployed):Connect(updateMusic))
		if inLobby() then
			updateMusic()
		end
	end
	local function hookCombatants(container: Instance)
		maid:Add(container.ChildAdded:Connect(watchLocalRecord))
		maid:Add(container.ChildRemoved:Connect(watchLocalRecord))
	end
	local combatants = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
	if combatants then
		hookCombatants(combatants)
	else
		maid:Add(ReplicatedStorage.ChildAdded:Connect(function(child)
			if child.Name == Keys.Instances.CombatantsFolder then
				hookCombatants(child)
				watchLocalRecord()
			end
		end))
	end
	watchLocalRecord()
	maid:Add(recordMaid)
	maid:Add(function()
		cancelRespawnTicks()
		cancelScheduled()
	end)

	installDevBridge()

	-- Warm the sample cache so the first plays are instant (yields in its own thread).
	-- (2026-10-12, live audit) Sound instances, not id strings (AudioController.PreloadSounds).
	task.spawn(function()
		local sounds = AudioController.PreloadSounds(SAMPLES)
		local ok, err = pcall(function()
			ContentProvider:PreloadAsync(sounds)
		end)
		for _, sound in sounds do
			sound:Destroy()
		end
		if not ok then
			log:Warn("sample preload failed: %s", tostring(err))
		end
	end)
end

function AudioController:Stop()
	started = false
	maid:Cleanup()
end

return AudioController
