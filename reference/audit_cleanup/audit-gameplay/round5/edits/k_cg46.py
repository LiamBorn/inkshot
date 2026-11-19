# client_gameplay#46 (Low), behind a switch: seconds, not frames. Switch `CountSeconds` on CharacterVisualController.Puppet
# and on ProjectileRenderer.ShotVfx (unset = off = frames, today's). On: a mid / far / off-screen puppet's pose
# countdown runs in 60ths of a second (a near puppet, interval 1, still poses every frame), so it poses as often at 30
# fps as at 144; a carried trail (rocket ink) with no Carry for 0.5 s is dropped (was 30 frames: 1 s at 30 fps, 0.2 s
# at 144). The low-fps look changes: look at it at 30 fps before turning it on. Pure helpers (poseTick,
# carrierForgotten) are exported for the spec.
C = 'StarterPlayer.StarterPlayerScripts.Client.'
EDITS = [
    (C + 'Controllers.CharacterVisualController.Puppet', [
        ('''function Puppet._step(self: Puppet, dt: number, ctx: FrameContext, profile: { [string]: number }?): { PuppetAnimator.Event }
''', '''-- (audit 2026-11-13, Round 5, client_gameplay#46) How far a pose countdown moves this frame: one frame, or (switch
-- CountSeconds on this module, an interval above 1) the frame's time in 60ths of a second. Pure: specs pass the switch.
local function poseTick(interval: number, dt: number, seconds: boolean): number
<T>return if seconds and interval > 1 then dt * 60 else 1
end
Puppet._poseTick = poseTick -- (specs)

function Puppet._step(self: Puppet, dt: number, ctx: FrameContext, profile: { [string]: number }?): { PuppetAnimator.Event }
'''),
        ('''<T>self._poseCountdown -= 1
<T>local update = self._poseDirty or self._poseCountdown <= 0
''', '''<T>-- (audit 2026-11-13, Round 5, client_gameplay#46) switch CountSeconds on this module (unset = off = frames, today's):
<T>-- the countdown runs in 60ths of a second, so a mid / far / off-screen puppet poses as often at 30 fps as at 144 (a
<T>-- near one, interval 1, still poses every frame)
<T>self._poseCountdown -= poseTick(interval, dt, script:GetAttribute("CountSeconds") == true)
<T>local update = self._poseDirty or self._poseCountdown <= 0
'''),
    ]),
    (C + 'Rendering.ProjectileRenderer.ShotVfx', [
        ('''<T>Frame: number, -- Step count of its last Carry
<T>Age: number, -- since it was dropped
''', '''<T>Frame: number, -- Step count of its last Carry
<T>At: number?, -- (audit 2026-11-13, client_gameplay#46) Step clock of its last Carry (CountSeconds)
<T>Age: number, -- since it was dropped
'''),
        ('''<T>(carrier :: Carrier).Frame = self._frame
''', '''<T>(carrier :: Carrier).Frame = self._frame
<T>local carriedNow = carrier :: Carrier
<T>carriedNow.At = self._clock
'''),
        ('''function Methods.Step(self: Self, dt: number, parts: { BasePart }, cframes: { CFrame })
''', '''-- (audit 2026-11-13, Round 5, client_gameplay#46) Whether a carried trail is forgotten (no Carry for a while): 30 Steps
-- (today's), or 0.5 s of Step time while the switch CountSeconds on this module is on. Pure: specs pass the switch.
local function carrierForgotten(bySeconds: boolean, frame: number, carrierFrame: number, clock: number, carrierAt: number?): boolean
<T>if bySeconds then
<T><T>return clock - (carrierAt or clock) > 0.5
<T>end
<T>return frame - carrierFrame > 30
end
ShotVfx._carrierForgotten = carrierForgotten -- (specs)

function Methods.Step(self: Self, dt: number, parts: { BasePart }, cframes: { CFrame })
'''),
        ('''<T>-- carried trails: forgotten ones (no Carry for a while) are dropped; dropped ones fade, then pool
<T>for key, carrier in self._carriers do
<T><T>if self._frame - carrier.Frame > 30 then
''', '''<T>-- carried trails: forgotten ones (no Carry for a while) are dropped; dropped ones fade, then pool. (audit 2026-11-13,
<T>-- Round 5, client_gameplay#46) switch CountSeconds on this module (unset = off = 30 frames, today's): 0.5 s at any fps
<T>local bySeconds = script:GetAttribute("CountSeconds") == true
<T>for key, carrier in self._carriers do
<T><T>if carrierForgotten(bySeconds, self._frame, carrier.Frame, self._clock, carrier.At) then
'''),
    ]),
]
