"""Shared.Config.CameraConfig: MatchThird.FireSpring (the 3RD PERSON fire view's ease)."""
NAME = "ReplicatedStorage.Shared.Config.CameraConfig"


def edit(s):
    s.insert_after("OutRate = 4, -- 1/s easing out of the fire view", '''
-- (2026-11-11, third-person polish; reference/tps_polish/CHANGES.md) the fire view moves on a critically damped
-- spring (rad/s in / out) in place of the two plain eases above: the same 7 studs with no snap at the start (the
-- dolly's top acceleration was 363 studs/s^2). FireSpring = nil = the eases of the morning (InRate / OutRate).
FireSpring = { In = 12, Out = 5 },
''')
