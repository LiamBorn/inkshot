"""CameraController.ThirdFrame: the fire view eases on a spring (no snap at its start)."""
NAME = "StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController.ThirdFrame"


def edit(s):
    s.insert_before("`cfg` (optional) replaces CameraConfig.MatchThird, so specs can drive Enabled = false and other numbers.", '''
(2026-11-11, third-person polish; reference/tps_polish) With MatchThird.FireSpring = { In, Out } (rad/s) the fire view
moves on a critically damped spring instead of the two plain eases: it starts from rest (measured: the dolly's top
acceleration 363 -> under 150 studs/s^2 for the same 7 studs) and never overshoots. Without it: InRate / OutRate.
''')
    s.insert_after("local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)", '''
local Spring = require(ReplicatedStorage.Shared.Utilities.Spring) -- (2026-11-11, third-person polish) the fire view's ease
''')
    s.replace_line("Fire: number, -- 0 .. 1: the fire view eased in", '''
Fire: number, -- 0 .. 1: the fire view eased in
FireV: number?, -- (2026-11-11) its speed (1/s) on the FireSpring
''')
    s.replace_line("state.On, state.Fire, state.FireUntil = 0, 0, -math.huge", '''
state.On, state.Fire, state.FireUntil = 0, 0, -math.huge
state.FireV = 0
''')
    s.replace_line("state.Fire = ease(state.Fire, if wantFire then 1 else 0, if wantFire then c.InRate else c.OutRate, step)", '''
-- (2026-11-11, third-person polish) the fire view on a spring (FireSpring), else the plain eases
local spring = c.FireSpring
if type(spring) == "table" and step > 0 then
    local target = if wantFire then 1 else 0
    local value, speed = Spring.step(state.Fire, state.FireV or 0, target, if wantFire then spring.In else spring.Out, step)
    if math.abs(value - target) < SNAP and math.abs(speed) < SNAP * 10 then
        value, speed = target, 0
    end
    state.Fire, state.FireV = math.clamp(value, 0, 1), speed
else
    state.Fire = ease(state.Fire, if wantFire then 1 else 0, if wantFire then c.InRate else c.OutRate, step)
    state.FireV = 0
end
''')
