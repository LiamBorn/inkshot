# client_gameplay#57 + #58 (Low), behind one switch: `VoicePriority` on AudioController (unset = off = today's: oldest
# voice stolen first with no priority, 48 one-shots on every device, a stolen loop stays silent). On (read at load):
# the player's own 2D voices (no position: hit markers, hurt, UI, their own loops) are never the victim of a newer
# voice of another kind (a newcomer of their own kind still replaces the oldest of them); a touch-only device plays at
# most 24 one-shots; a loop another voice took (FXController's charge loops, its local loops) starts again only once
# a voice is free for its cue (so two chargers never steal back and forth). Pure rules in VoiceAllocator (spec).
C = 'StarterPlayer.StarterPlayerScripts.Client.Controllers.'
A = C + 'AudioController'
EDITS = [
    (A + '.VoiceAllocator', [
        ('''<T>  * MaxLoops: the same for loops (loops never steal one-shots and vice versa).
''', '''<T>  * MaxLoops: the same for loops (loops never steal one-shots and vice versa).
<T>  * (audit 2026-11-13, client_gameplay#57/#58) Kept voices (Add's `keep`: AudioController's switch VoicePriority
<T>    marks the player's own 2D voices) are never stolen for a voice that is not kept itself; HasRoom tells whether a
<T>    new voice would start without stealing (a stolen loop is restarted only then).
'''),
        ('''type Entry = { Id: number, Cue: string, StartedAt: number, Loop: boolean, Order: number }
''', '''type Entry = { Id: number, Cue: string, StartedAt: number, Loop: boolean, Order: number, Keep: boolean? }
'''),
        ('''<T>Admit: (self: VoiceAllocator, cue: string, rules: CueRules, now: number, loop: boolean) -> Admission,
<T>Add: (self: VoiceAllocator, id: number, cue: string, now: number, loop: boolean) -> (),
''', '''<T>Admit: (self: VoiceAllocator, cue: string, rules: CueRules, now: number, loop: boolean, keep: boolean?) -> Admission,
<T>Add: (self: VoiceAllocator, id: number, cue: string, now: number, loop: boolean, keep: boolean?) -> (),
<T>HasRoom: (self: VoiceAllocator, cue: string, rules: CueRules, loop: boolean) -> boolean,
'''),
        ('''-- Oldest entry matching the filter, excluding ids already chosen.
local function oldest(self: VoiceAllocator, cue: string?, loop: boolean, exclude: { [number]: boolean }): Entry?
<T>local best: Entry? = nil
<T>for _, entry in self._entries do
<T><T>if entry.Loop == loop and (cue == nil or entry.Cue == cue) and not exclude[entry.Id] then
<T><T><T>if
<T><T><T><T>best == nil
<T><T><T><T>or entry.StartedAt < best.StartedAt
<T><T><T><T>or (entry.StartedAt == best.StartedAt and entry.Order < best.Order)
<T><T><T>then
<T><T><T><T>best = entry
<T><T><T>end
<T><T>end
<T>end
<T>return best
end
''', '''-- Oldest entry matching the filter, excluding ids already chosen. (audit 2026-11-13, client_gameplay#57) A kept entry
-- is only chosen when nothing else matches and `takeKept` is true (a kept newcomer may replace its own kind).
local function oldest(self: VoiceAllocator, cue: string?, loop: boolean, exclude: { [number]: boolean }, takeKept: boolean?): Entry?
<T>local best: Entry? = nil
<T>local bestKept: Entry? = nil
<T>for _, entry in self._entries do
<T><T>if entry.Loop == loop and (cue == nil or entry.Cue == cue) and not exclude[entry.Id] then
<T><T><T>if entry.Keep then
<T><T><T><T>local kept = bestKept
<T><T><T><T>if kept == nil or entry.StartedAt < kept.StartedAt or (entry.StartedAt == kept.StartedAt and entry.Order < kept.Order) then
<T><T><T><T><T>bestKept = entry
<T><T><T><T>end
<T><T><T>elseif
<T><T><T><T>best == nil
<T><T><T><T>or entry.StartedAt < best.StartedAt
<T><T><T><T>or (entry.StartedAt == best.StartedAt and entry.Order < best.Order)
<T><T><T>then
<T><T><T><T>best = entry
<T><T><T>end
<T><T>end
<T>end
<T>if best == nil and takeKept then
<T><T>return bestKept
<T>end
<T>return best
end
'''),
        ('''function VoiceAllocator.Admit(self: VoiceAllocator, cue: string, rules: CueRules, now: number, loop: boolean): Admission
''', '''function VoiceAllocator.Admit(self: VoiceAllocator, cue: string, rules: CueRules, now: number, loop: boolean, keep: boolean?): Admission
'''),
        ('''<T>while countWhere(self, cue, loop, chosen) >= perCue do
<T><T>local victim = oldest(self, cue, loop, chosen)
''', '''<T>while countWhere(self, cue, loop, chosen) >= perCue do
<T><T>local victim = oldest(self, cue, loop, chosen, keep == true)
'''),
        ('''<T>while countWhere(self, nil, loop, chosen) >= cap do
<T><T>local victim = oldest(self, nil, loop, chosen)
''', '''<T>while countWhere(self, nil, loop, chosen) >= cap do
<T><T>local victim = oldest(self, nil, loop, chosen, keep == true)
'''),
        ('''function VoiceAllocator.Add(self: VoiceAllocator, id: number, cue: string, now: number, loop: boolean)
<T>self._order += 1
<T>self._entries[id] = { Id = id, Cue = cue, StartedAt = now, Loop = loop, Order = self._order }
end
''', '''function VoiceAllocator.Add(self: VoiceAllocator, id: number, cue: string, now: number, loop: boolean, keep: boolean?)
<T>self._order += 1
<T>self._entries[id] = { Id = id, Cue = cue, StartedAt = now, Loop = loop, Order = self._order, Keep = if keep then true else nil }
end

-- (audit 2026-11-13, Round 5, client_gameplay#58) Whether a new voice of `cue` would start without stealing one: its
-- own Max and the loop / one-shot cap both have room (MinGap is not checked).
function VoiceAllocator.HasRoom(self: VoiceAllocator, cue: string, rules: CueRules, loop: boolean): boolean
<T>local options = self._options
<T>local perCue = math.max(1, math.floor(positive(rules.Max, options.DefaultMax)))
<T>local cap = if loop then options.MaxLoops else options.MaxVoices
<T>local none: { [number]: boolean } = {}
<T>return countWhere(self, cue, loop, none) < perCue and countWhere(self, nil, loop, none) < cap
end
'''),
    ]),
    (A, [
        ('''<T>  :StopCue(cue, fade?): number                 (Chat 43) fades out the playing one-shots of a cue
''', '''<T>  :StopCue(cue, fade?): number                 (Chat 43) fades out the playing one-shots of a cue
<T>  :CanRestartLoop(cue): boolean                (audit 2026-11-13, cg#58) switch VoicePriority on and a new loop of
<T>                                               the cue would steal nothing (false while the switch is off)
'''),
        ('''local allocator = VoiceAllocator.new({
<T>MaxVoices = AudioConfig.MaxVoices,
''', '''-- (audit 2026-11-13, Round 5, client_gameplay#57/#58) switch VoicePriority on this module (read at load; unset = off =
-- today's): the player's own 2D voices are kept (never stolen for another kind of voice), a touch-only device plays at
-- most TOUCH_MAX_VOICES one-shots, and a stolen loop may start again once a voice is free (CanRestartLoop)
local VOICE_PRIORITY = script:GetAttribute("VoicePriority") == true
local TOUCH_MAX_VOICES = 24
local allocator = VoiceAllocator.new({
<T>MaxVoices = if VOICE_PRIORITY and UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
<T><T>then math.min(TOUCH_MAX_VOICES, AudioConfig.MaxVoices)
<T><T>else AudioConfig.MaxVoices,
'''),
        ('''<T>local now = os.clock()
<T>local admission = allocator:Admit(cue, spec, now, false)
''', '''<T>local now = os.clock()
<T>local keep = VOICE_PRIORITY and position == nil -- (cg#57) the player's own 2D voice (nil = off)
<T>local admission = allocator:Admit(cue, spec, now, false, keep)
'''),
        ('''<T>allocator:Add(voice.Id, cue, now, false)
''', '''<T>allocator:Add(voice.Id, cue, now, false, keep)
'''),
        ('''<T>local now = os.clock()
<T>local admission = allocator:Admit(cue, spec, now, true)
''', '''<T>local now = os.clock()
<T>local keep = VOICE_PRIORITY and position == nil -- (cg#57) the player's own 2D loop (false = off)
<T>local admission = allocator:Admit(cue, spec, now, true, keep)
'''),
        ('''<T>allocator:Add(voice.Id, cue, now, true)
''', '''<T>allocator:Add(voice.Id, cue, now, true, keep)
'''),
        ('''function AudioController:HasCue(cue: string): boolean
<T>return CUES[ALIASES[cue] or cue] ~= nil
end
''', '''function AudioController:HasCue(cue: string): boolean
<T>return CUES[ALIASES[cue] or cue] ~= nil
end

-- (audit 2026-11-13, Round 5, client_gameplay#58) Whether a loop of `cue` that another voice took may start again now:
-- the switch VoicePriority is on and a new one would steal nothing (so two chargers never steal back and forth).
function AudioController:CanRestartLoop(cue: string): boolean
<T>if not VOICE_PRIORITY then
<T><T>return false
<T>end
<T>local name = ALIASES[cue] or cue
<T>local spec = CUES[name]
<T>return spec ~= nil and allocator:HasRoom(name, spec, true)
end
'''),
    ]),
    (C + 'FXController', [
        ('''local function onChargeTelegraph(shooterId: number, variant: string, origin: Vector3)
''', '''-- (audit 2026-11-13, Round 5, client_gameplay#58) AudioController:CanRestartLoop (its switch VoicePriority on and a voice
-- free); false when the switch is off or the controller has no such method (an older one, a spec's stand-in), so the
-- handles are not even asked then
local function canRestartLoop(cue: string): boolean
<T>local audio = AudioController :: any
<T>if type(audio.CanRestartLoop) ~= "function" then
<T><T>return false
<T>end
<T>local ok, yes = pcall(audio.CanRestartLoop, audio, cue)
<T>return ok and yes == true
end

local function onChargeTelegraph(shooterId: number, variant: string, origin: Vector3)
'''),
        ('''<T>local entry = remoteChargeLoops[shooterId]
<T>if entry ~= nil then
<T><T>entry.Seen = now
<T><T>pcall(function()
<T><T><T>entry.Handle:Set({ Position = origin })
<T><T>end)
<T><T>return
<T>end
''', '''<T>local entry = remoteChargeLoops[shooterId]
<T>if entry ~= nil then
<T><T>entry.Seen = now
<T><T>-- (audit 2026-11-13, Round 5, client_gameplay#58) a charge loop another charger's took starts again once a voice
<T><T>-- is free (AudioController's switch VoicePriority; off = it stays silent, as before)
<T><T>local okPlaying, playing = true, true
<T><T>if canRestartLoop("ChargerCharge") then
<T><T><T>okPlaying, playing = pcall(function(): boolean
<T><T><T><T>return entry.Handle:IsPlaying()
<T><T><T>end)
<T><T>end
<T><T>if okPlaying and not playing then
<T><T><T>local okStart, fresh = pcall(AudioController.StartLoop, AudioController, "ChargerCharge", origin, { Volume = 0.5 })
<T><T><T>if okStart and fresh ~= nil then
<T><T><T><T>entry.Handle = fresh
<T><T><T>end
<T><T><T>return
<T><T>end
<T><T>pcall(function()
<T><T><T>entry.Handle:Set({ Position = origin })
<T><T>end)
<T><T>return
<T>end
'''),
        ('''<T>local handle = entry.Handle
<T>if handle == nil then
<T><T>return
<T>end
<T>if volume <= 0 and entry.Volume < 0.01 and now - entry.WantedAt > LOOP_LINGER then
''', '''<T>local handle = entry.Handle
<T>if handle == nil then
<T><T>return
<T>end
<T>-- (audit 2026-11-13, Round 5, client_gameplay#58) a loop another voice took starts again once a voice is free
<T>-- (AudioController's switch VoicePriority; off = it stays silent until the loop is wanted again, as before)
<T>if volume > 0 and canRestartLoop(cue) and not handle:IsPlaying() then
<T><T>local ok, fresh = pcall(AudioController.StartLoop, AudioController, cue, nil, { Volume = 0, Pitch = pitch })
<T><T>entry.Handle = if ok then fresh else nil
<T><T>if entry.Handle == nil then
<T><T><T>return
<T><T>end
<T><T>handle = entry.Handle :: any
<T>end
<T>if volume <= 0 and entry.Volume < 0.01 and now - entry.WantedAt > LOOP_LINGER then
'''),
    ]),
]
