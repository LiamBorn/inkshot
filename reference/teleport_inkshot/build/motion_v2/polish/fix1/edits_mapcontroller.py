"""Polish fix round 1: exact-string edits for MapController (the same old/new pairs go to multi_edit).
python3 edits_mapcontroller.py -> work/MapController.lua + edits/MapController.json"""
import json, os
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, 'before', 'MapController.lua'), encoding='utf-8').read()
E = []

E.append(("""	    stick cursor drives lighter springs (Look.Pad), and the crane turns once from the gameplay heading to the
	    stage's (MapCamera.blend's "Turn" path, craneTurn keeping its way mid-crane: no flip when facing the own base,
	    no late twist). Rollbacks: MapCamera's LookTuning attribute "V1" = the first 2026-10-16 Look-to exactly (yaw,""",
"""	    stick cursor drives lighter springs (Look.Pad), and the crane turns once from the gameplay heading to the
	    stage's (MapCamera.blend's "Arc" path, craneTurn keeping its way mid-crane: no flip when facing the own base,
	    no late twist). (polish fix round 1) The "Arc" crane keeps the stage framed as it climbs (the look-at crane's
	    look point, taken round the lens), and a Super Jump launch seeds its close's way round toward where the flight
	    camera will be (MapCamera.closeTurn / flightTurn with CameraConfig.Flight, once per launch: craneLaunchSeeded),
	    so it never spins the long way.
	    Rollbacks: MapCamera's LookTuning attribute "V1" = the first 2026-10-16 Look-to exactly (yaw,"""))

E.append(("""local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
""",
"""local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig) -- (polish fix round 1) the flight camera's turn
"""))


E.append(("""local craneTurn: number? = nil
""",
"""local craneTurn: number? = nil
-- (polish fix round 1) whether this Super Jump launch's close already has its way round seeded (MapCamera.closeTurn)
local craneLaunchSeeded = false
"""))

E.append(("""--[[
	(2026-10-06) The diorama's overhead camera, after CameraController set this frame's gameplay pose (this render
	step runs at Camera + 2): eased in and out with the map (its own factor eases out during the local Super Jump's
	flight), fitted to the stage for the screen's shape, leaned a touch toward the map cursor. Only in Follow /
	Spectate (cut scenes and the judge's overview keep their camera).
]]
local function stepCamera(dt: number, camera: Camera?, diorama: boolean)
	if dt ~= dt or math.abs(dt) == math.huge then
		dt = 0 -- (motion v2 polish) a NaN / inf frame time never reaches the crane, the settle or the springs
	end
	local travelling = localJump ~= nil and (localJump :: LocalJump).Phase == "Travel"
""",
"""--[[
	(polish fix round 1) How far CameraController's flight camera will have turned toward the landing by the time the
	crane is down (MapCamera.flightTurn with CameraConfig.Flight over the rest of the close): the launch's seed.
]]
local function launchTurn(gameplay: CFrame): number
	local jump = localJump
	local landing = if jump ~= nil then jump.To else nil
	if landing == nil then
		return 0
	end
	local root = CharacterController:GetRootPart()
	local from = if root ~= nil then root.Position else gameplay.Position
	local flight = CameraConfig.Flight -- read only: how the flight camera turns toward the landing
	return MapCamera.flightTurn(gameplay, from, landing, flight.YawRate, flight.MinTurnDistance, cameraK * MAP.CloseTime)
end

--[[
	(2026-10-06) The diorama's overhead camera, after CameraController set this frame's gameplay pose (this render
	step runs at Camera + 2): eased in and out with the map (its own factor eases out during the local Super Jump's
	flight), fitted to the stage for the screen's shape, leaned a touch toward the map cursor. Only in Follow /
	Spectate (cut scenes and the judge's overview keep their camera).
]]
local function stepCamera(dt: number, camera: Camera?, diorama: boolean)
	if dt ~= dt or math.abs(dt) == math.huge then
		dt = 0 -- (motion v2 polish) a NaN / inf frame time never reaches the crane, the settle or the springs
	end
	local travelling = localJump ~= nil and (localJump :: LocalJump).Phase == "Travel"
	if not travelling then
		craneLaunchSeeded = false -- (polish fix round 1) the next launch seeds its close again
	end
"""))

E.append(("""	-- (motion v2 polish) V2's crane turns once and keeps its way mid-crane (craneTurn; nil in V1 / Lean)
	local cframe, fov, turn""",
"""	-- (polish fix round 1) the Super Jump's launch closes the crane while the flight camera swings toward the landing:
	-- seed the crane's way round once so it ends where that camera will be (it spun the long way, up to ~300 degrees).
	-- V2's "Arc" crane only (blend ignores the turn on the V1 / Lean look-at crane)
	if travelling and not craneLaunchSeeded and MapCamera.Crane.Path ~= "LookAt" then
		craneLaunchSeeded = true
		craneTurn = MapCamera.closeTurn(camera.CFrame, pose, launchTurn(camera.CFrame))
	end
	-- (motion v2 polish) V2's crane turns once and keeps its way mid-crane (craneTurn; nil in V1 / Lean)
	local cframe, fov, turn"""))

E.append(("""			CraneTurn = if craneTurn ~= nil then math.deg(craneTurn :: number) else nil,
""",
"""			CraneTurn = if craneTurn ~= nil then math.deg(craneTurn :: number) else nil,
			LaunchSeeded = craneLaunchSeeded, -- (polish fix round 1) this launch's close has its way round seeded
"""))

out = src
for old, new in E:
    assert out.count(old) == 1, old[:80]
    out = out.replace(old, new)
open(os.path.join(HERE, 'work', 'MapController.lua'), 'w', encoding='utf-8').write(out)
json.dump([{'old_string': o, 'new_string': n} for o, n in E], open(os.path.join(HERE, 'edits', 'MapController.json'), 'w'), indent=1)
h = 0
for b in out.encode('utf-8'):
    h = (h * 31 + b) % 4294967296
print('work/MapController.lua', len(out.encode('utf-8')), h)
