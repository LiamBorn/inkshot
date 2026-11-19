# polish fix round 2: MapCamera edit pairs ('»' = tab). Applied in order by apply.py (multi_edit semantics).
# Kept clear of the text another in-flight session ("polish2") plans to replace: only the flightTurn tail and the
# header's Rollback line are touched.
def T(s):
    return s.replace('»', '\t')


EDITS = [
    # 1. the header: one line before the rollback line
    (T('''»    Rollback: this module's LookTuning attribute "V1" = the first 2026-10-16 Look-to exactly (yaw 11, pitch 5,
'''), T('''»    (polish fix round 2) seedTurn takes a Super Jump launch's seed only where the switch barely shows (SeedSpeed:
»    the crane at the top, just off it or nearly down); a launch mid-crane keeps the crane's own way round (no flip).
»    Rollback: this module's LookTuning attribute "V1" = the first 2026-10-16 Look-to exactly (yaw 11, pitch 5,
''')),
    # 2. seedTurn, right after flightTurn
    (T('''»return finite(wrapAngle(math.atan2(-dx, -dz) - yaw) * share, 0)
end
'''), T('''»return finite(wrapAngle(math.atan2(-dx, -dz) - yaw) * share, 0)
end

-- (polish fix round 2) the angle (radians, 0..pi) between two rotations
local function turnAngle(a: CFrame, b: CFrame): number
»local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = a.Rotation:ToObjectSpace(b.Rotation):GetComponents()
»return math.atan2(Vector3.new(r21 - r12, r02 - r20, r10 - r01).Magnitude / 2, (r00 + r11 + r22 - 1) / 2)
end

-- (polish fix round 2) how fast a launch's seed may move the view the player already sees, over the frame it lands
-- on (seedTurn; radians per second, the frame capped at 1/20 s): well under the crane's own top speed (about 1060
-- degrees/s): 10 degrees at 60 fps, 4.2 at 144, 20 at 30. A launch a frame after the map was let go still takes the
-- seed (2.6 degrees at 60 fps); mid-crane, where the other way round is tens of degrees off, the crane keeps its way
MapCamera.SeedSpeed = math.rad(600)

--[[
»(polish fix round 2) The way round a Super Jump launch's close takes: closeTurn's `seed` where the switch barely
»shows, else the crane's own (`current`, the turn blend returned last frame). Switching the way round moves the view
»by 2 pi x the share of the turn the crane has taken, so the seed is taken only when the view the player saw last
»frame (blend at that frame's eased open factor `e`, with this frame's gameplay camera and stage pose) moves by at
»most SeedSpeed x `dt` (this frame's seconds, at most 1/20): the crane at the top (either way lands on the stage
»pose), just off it (a launch a frame or two after the map was let go) or nearly down. A launch mid-crane (a peek let
»go during the charge, damage closing the map, a launch while it still opens) keeps the crane's way, so the view never
»flips (fix round 1's seed swung it up to 180 degrees in one frame); that close may then swing round with the flight
»camera (the longer way) instead. Path-agnostic (it asks blend); on the look-at crane blend ignores the turn, so the
»seed is always "taken". A missing or non-finite `current` takes the seed; a non-finite seed keeps `current`; a
»non-finite `dt` allows no move (the seed only where both ways show the same view).
]]
function MapCamera.seedTurn(gameplay: CFrame, gameplayFov: number, stagePose: CFrame, stageLook: Vector3, e: number, current: number?, seed: number, dt: number): number?
»if seed ~= seed or math.abs(seed) == math.huge then
»»return current
»end
»if current == nil or current ~= current or math.abs(current :: number) == math.huge then
»»return seed
»end
»local kept = MapCamera.blend(gameplay, gameplayFov, stagePose, stageLook, finite(e, 0), nil, current)
»local seeded = MapCamera.blend(gameplay, gameplayFov, stagePose, stageLook, finite(e, 0), nil, seed)
»if turnAngle(kept, seeded) <= MapCamera.SeedSpeed * math.clamp(finite(dt, 0), 0, 1 / 20) then
»»return seed
»end
»return current
end
''')),
]
