"""CameraController.FollowRig: the shot kick's sideways part (RecoilYaw) and the view-motion scale (Motion)."""
NAME = "StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController.FollowRig"


def edit(s):
    s.insert_after("Center: number?, -- 0..1 the lens back from over the shoulder (1 = the subject on the aim line)", '''
-- (2026-11-11, third-person polish; reference/tps_polish) optional, nil = 0 / 1
RecoilYaw: number?, -- a shot's sideways kick (radians, + = right): the shared recoil model's yaw, with RecoilKick
Motion: number?, -- 0..1 scale of the rig's own extra motion (strafe look-ahead, landing dip): the ViewMotion setting
''')
    s.insert_before("(2026-11-11, weapon inspect in third person; reference/weapon_inspect/build/third/CHANGES.md) Optional input Center", '''
(2026-11-11, third-person polish; reference/tps_polish/CHANGES.md) Optional inputs: RecoilYaw = a shot's sideways kick
(radians, + = right), turned with RecoilKick and nothing else, so the aim ray agrees in both views (ONE recoil model:
Shared.Weapons.Recoil through CameraController); Motion = 0..1 scale of the strafe look-ahead and the landing dip (the
ViewMotion setting's "Reduced"). nil = 0 and 1 = the rig as before.
''')
    s.replace("local sideTarget = if input.Flight",
              "else MathUtil.clamp(lateral * FOLLOW.StrafeLookAheadTime, -FOLLOW.StrafeLookAheadMax, FOLLOW.StrafeLookAheadMax)", '''
local motion = input.Motion or 1 -- (2026-11-11, third-person polish) the ViewMotion setting scales the extras
local sideTarget = if input.Flight
    then 0
    else MathUtil.clamp(lateral * FOLLOW.StrafeLookAheadTime, -FOLLOW.StrafeLookAheadMax, FOLLOW.StrafeLookAheadMax) * motion
''')
    s.replace("self._dipVelocity -=",
              "MathUtil.clamp((landSpeed - FOLLOW.DipMinSpeed) * FOLLOW.DipImpulsePerSpeed, 0, FOLLOW.DipMaxImpulse)", '''
self._dipVelocity -=
    MathUtil.clamp((landSpeed - FOLLOW.DipMinSpeed) * FOLLOW.DipImpulsePerSpeed, 0, FOLLOW.DipMaxImpulse) * motion
''')
    s.replace_line("output.CFrame = CFrame.new(lens) * CFrame.fromOrientation(input.Pitch + input.RecoilKick, input.Yaw, 0)", '''
-- (2026-11-11, third-person polish) a shot's kick: the pitch as before, plus its sideways part (+ = right)
output.CFrame = CFrame.new(lens)
    * CFrame.fromOrientation(input.Pitch + input.RecoilKick, input.Yaw - (input.RecoilYaw or 0), 0)
''')
