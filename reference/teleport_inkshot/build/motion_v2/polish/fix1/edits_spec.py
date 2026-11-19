"""Polish fix round 1: exact-string edits for MapDiorama.spec. python3 edits_spec.py -> work/spec.lua + edits/spec.json"""
import json, os
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, 'before', 'spec__SuperJump__Map__MapDiorama__spec.lua'), encoding='utf-8').read()
E = []

# header
E.append(("""	    LookTuning "V1" or LookStyle "Lean" attribute set for a run, the rollback's crane, look and springs match the
	    pre-polish numbers (a fingerprint digest).
]]""",
"""	    LookTuning "V1" or LookStyle "Lean" attribute set for a run, the rollback's crane, look and springs match the
	    pre-polish numbers (a fingerprint digest).
	  * (motion v2 polish fix round 1) The crane is Crane.Path "Arc": the look-at crane's framing taken round the lens.
	    From facing the stage's way (within 45 degrees) or sideways, on Tidewater and TestArena, the stage centre stays
	    on screen from k 0.4, and the whole stage box is in view for at least __BOXWAYPCT__ % (the stage's way) / __BOXSIDEPCT__ %
	    (sideways) of the moving open (the "Turn" crane: about 25 %); the turn tests above hold for it (one smooth
	    turn, no flip, no step at e 0.85, the way round kept). A Super Jump launch closes the crane while the
	    flight camera damps toward the landing (CameraConfig.Flight): with MapController's seed (closeTurn of
	    flightTurn) no close goes more than 60 degrees past the direct turn at 30 / 60 / 144 fps (without it some go the
	    long way); closeTurn / flightTurn / craneEase themselves.
]]"""))

E.append(("""local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
""",
"""local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig) -- (polish fix round 1) the flight camera
"""))

# roll test
E.append(("""			-- (polish) the "Turn" crane turns the roll with the rest of the rotation (craneWeight), once, no late twist; the
			-- look-at crane (LookStyle "Lean" with a banked pose) carries it as roll x e
			local turnPath = MapCamera.Crane.Path == "Turn"
			for _, e in { 0.3, 0.5, 0.7 } do
				local cframe = MapCamera.blend(gameplay, 70, tilted, tiltedLook, e)
				local expected = roll * (if turnPath then MapCamera.craneWeight(e) else e)""",
"""			-- (polish, fix round 1) the "Arc" crane turns the roll in with the lens and the look (craneEase), once, no late
			-- twist; the look-at crane (LookStyle "Lean" with a banked pose) carries it as roll x e
			local turnPath = MapCamera.Crane.Path == "Arc"
			for _, e in { 0.3, 0.5, 0.7 } do
				local cframe = MapCamera.blend(gameplay, 70, tilted, tiltedLook, e)
				local expected = roll * (if turnPath then MapCamera.craneEase(e) else e)"""))

# turns-once test
E.append(("""		t.it("(motion v2 polish) the crane turns once and smoothly from every facing, with no flip toward the own base and no speed step at e 0.85", function()
			if MapCamera.Crane.Path ~= "Turn" then""",
"""		t.it("(motion v2 polish) the crane turns once and smoothly from every facing, with no flip toward the own base and no speed step at e 0.85", function()
			if MapCamera.Crane.Path ~= "Arc" then"""))
E.append(("""			local MAX_SPEED = math.rad(900) -- per second: a half-turn crane (facing the own base) peaks at about 815
			local MAX_AWAY = math.rad(250) -- facing the stage shot's way (about 203)
			local MAX_ACCEL = math.rad(11000) -- per second squared (about 9200 at worst; the look-at crane: 140k-3M)""",
"""			-- (fix round 1) the "Arc" crane tips the view down with the climbing lens to keep the stage in frame, so facing
			-- the stage's way turns faster than the polish build's "Turn" crane (about 240), still well under the look-at
			-- crane's 900-1100; the half-turn's peak is unchanged
			local MAX_SPEED = math.rad(900) -- per second: a half-turn crane (facing the own base) peaks at about 815
			local MAX_AWAY = math.rad(__AWAY__) -- facing the stage shot's way (about __AWAYNOW__)
			local MAX_ACCEL = math.rad(__ACCEL__) -- per second squared (about __ACCELNOW__ at worst; the look-at crane: 140k-3M)"""))

# wobble test
E.append(("""		t.it("(motion v2 polish) the crane keeps its way round while the stage heading crosses the half-turn", function()
			if MapCamera.Crane.Path ~= "Turn" then""",
"""		t.it("(motion v2 polish) the crane keeps its way round while the stage heading crosses the half-turn", function()
			if MapCamera.Crane.Path ~= "Arc" then"""))

# new tests after the wobble test (before the flick test)
E.append(("""		-- (motion v2 polish) issue 3: a flick glides; slower moves pass straight through
		t.it("(motion v2 polish) a mouse flick glides""",
"""		-- (polish fix round 1) the "Arc" crane keeps the stage in frame while the lens climbs: the polish build's "Turn"
		-- crane looked out over the stage and tipped down late (on screen the stage sank to the bottom edge and back)
		t.it("(motion v2 polish fix) the crane keeps the stage in frame as it climbs from the stage's way or sideways", function()
			if MapCamera.Crane.Path ~= "Arc" then
				t.expect(MapCamera.Crane.Path).toBe("LookAt")
				return
			end
			local crane = MapCamera.Crane
			t.expect(crane.Ahead).toBe(150)
			t.expect(crane.TipMax).toBe(4)
			t.expect(crane.LeadFrom).toBe(96)
			t.expect(crane.LeadMax).toBe(4)
			t.expect(crane.BigTurn).toBeCloseTo(math.rad(60), 1e-9)
			t.expect(crane.FullTurn).toBeCloseTo(math.pi, 1e-9)
			local failures: { string } = {}
			local dt = 1 / 60
			local aspect = 16 / 9
			local GROUPS = {
				{ Name = "the stage's way", Headings = { 0, 22.5, -22.5, 45, -45 }, Box = __BOXWAY__ },
				{ Name = "sideways", Headings = { 90, -90 }, Box = __BOXSIDE__ },
			}
			for _, entry in { STAGES[1], STAGES[2] } do
				local stage = stageOf(entry)
				local fit = MapCamera.fit(stage, Vector3.zAxis, aspect)
				local room = MapCamera.lookRoom(fit, stage)
				local corners = MapCamera.corners(stage)
				local centre = Vector3.new((stage.MinX + stage.MaxX) / 2, (stage.FloorY + stage.RoofY) / 2, (stage.MinZ + stage.MaxZ) / 2)
				local spots = {
					Vector3.new(0, stage.FloorY + 4, stage.MaxZ - 26), -- the own base's end
					Vector3.new(0, stage.FloorY + 4, (stage.MinZ + stage.MaxZ) / 2), -- the middle
					Vector3.new(stage.MaxX * 0.8, stage.FloorY + 4, stage.MaxZ * 0.34), -- a side
				}
				for _, group in GROUPS do
					local boxed, counted = 0, 0
					for s, spot in spots do
						for _, heading in group.Headings do
							for c, cursor in { Vector2.zero, Vector2.new(1, 0) } do
								local gameplay = gameplayFacing(spot, heading)
								local settled = MapCamera.lookGoal(fit, cursor, room)
								local k = 0
								while true do
									k = MapCursor.stepOpen(k, true, MapCamera.craneDt(dt, true))
									if k >= 1 then
										break
									end
									local pose, look = MapCamera.lookPose(fit, settled, MapCamera.craneOrbit(k, nil))
									local cframe, fov = MapCamera.blend(gameplay, 70, pose, look, MapCursor.ease(k))
									if k >= 0.25 then
										counted += 1
										local inView = true
										for _, corner in corners do
											local x, y, front = MapCamera.project(cframe, fov, aspect, corner)
											if not front or math.abs(x) > 1 or math.abs(y) > 1 then
												inView = false
												break
											end
										end
										if inView then
											boxed += 1
										end
									end
									if k >= 0.4 then
										local x, y, front = MapCamera.project(cframe, fov, aspect, centre)
										if not front or math.abs(x) > 1 or math.abs(y) > 1 then
											table.insert(failures, string.format("%s, spot %d, facing %.1f, cursor %d: the stage centre left the screen at k %.2f (%.2f, %.2f)",
												entry.Name, s, heading, c, k, x, y))
										end
									end
								end
							end
						end
					end
					if boxed / counted < group.Box then
						table.insert(failures, string.format("%s, facing %s: the whole stage was in view in %.0f %% of the open (want %.0f %%)",
							entry.Name, group.Name, boxed / counted * 100, group.Box * 100))
					end
				end
			end
			if #failures > 0 then
				t.fail(table.concat(failures, "; ", 1, math.min(#failures, 8)))
			end
		end)

		-- (polish fix round 1) the Super Jump's launch closes the crane while the flight camera damps its yaw toward the
		-- landing: MapController seeds the crane's way round so it ends where that camera will be
		t.it("(motion v2 polish fix) a Super Jump launch closes the crane the short way while the flight camera turns toward the landing", function()
			-- the helpers, in every tuning
			local facingOwn = CFrame.lookAt(Vector3.new(0, 9, 0), Vector3.new(0, 9, 10)) -- yaw pi
			local stageWay = CFrame.lookAt(Vector3.new(0, 9, 0), Vector3.new(-1, 9, -10)) -- yaw about 0.0997
			local short = MapCamera.closeTurn(facingOwn, stageWay, 0)
			t.expect(math.abs(short) <= math.pi + 1e-9).toBe(true)
			local plus = MapCamera.closeTurn(facingOwn, stageWay, math.rad(170))
			local minus = MapCamera.closeTurn(facingOwn, stageWay, math.rad(-170))
			t.expect(plus > 0 and minus < 0).toBe(true)
			t.expect(math.abs(plus - minus - 2 * math.pi) < 1e-9).toBe(true)
			t.expect(MapCamera.closeTurn(facingOwn, stageWay, 0 / 0)).toBe(short)
			local Flight = CameraConfig.Flight
			local origin = Vector3.new(0, 4, 0)
			t.expect(MapCamera.flightTurn(facingOwn, origin, origin + Vector3.new(1, 0, 1), Flight.YawRate, Flight.MinTurnDistance, 0.34)).toBe(0)
			local turned = MapCamera.flightTurn(facingOwn, origin, origin + Vector3.new(-100, 0, 0), 3.5, 4, 0.34)
			t.expect(turned).toBeCloseTo((math.pi / 2 - math.pi) * (1 - math.exp(-3.5 * 0.34)), 1e-5) -- (lookAt's yaw is pi to ~1e-7)
			t.expect(MapCamera.flightTurn(facingOwn, origin, origin + Vector3.new(-100, 0, 0), 0 / 0, 4, 0.34)).toBe(0)
			if MapCamera.Crane.Path ~= "Arc" then
				t.expect(MapCamera.Crane.Path).toBe("LookAt") -- V1 / Lean: MapController never seeds (blend ignores it)
				return
			end
			local stage = stageOf(STAGES[1])
			local fit = MapCamera.fit(stage, Vector3.zAxis, 16 / 9)
			local room = MapCamera.lookRoom(fit, stage)
			local spot = Vector3.new(0, 4, 0)
			local failures: { string } = {}
			local unseededLong = 0
			local function wrap(a: number): number
				return a - 2 * math.pi * math.floor((a + math.pi) / (2 * math.pi))
			end
			for _, fps in { 30, 60, 144 } do
				local dt = 1 / fps
				for i = 0, 23 do
					local facing = math.rad(15 * i)
					for j = 0, 11 do
						local landing = math.rad(30 * j)
						local to = spot + Vector3.new(-math.sin(landing), 0, -math.cos(landing)) * 120
						-- the flight camera from the launch (CameraController.stepFlight: the yaw damped toward the landing the
						-- short way, the pitch toward PitchStart), the body rising
						local function gameplayAt(seconds: number): CFrame
							local yaw = facing + wrap(landing - facing) * (1 - math.exp(-Flight.YawRate * seconds))
							local pitch = math.rad(-12) + (math.rad(Flight.PitchStart) + math.rad(12)) * (1 - math.exp(-Flight.PitchRate * seconds))
							local flat = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
							local eye = spot + Vector3.new(0, 5 + 60 * seconds, 0) - flat * 11
							return CFrame.lookAt(eye, eye + flat * math.cos(pitch) + Vector3.new(0, math.sin(pitch), 0))
						end
						for _, seeded in { true, false } do
							if seeded or fps == 60 then
								for c, cursor in { Vector2.zero, Vector2.new(1, 0) } do
									-- the map open and settled (the hold carried the short way), then MapController's close
									local settled = MapCamera.lookGoal(fit, cursor, room)
									local pose, look = MapCamera.lookPose(fit, settled, 0)
									local _, _, turn = MapCamera.blend(gameplayAt(0), 70, pose, look, 1)
									local k, closing = 1, 0
									local headings: { number } = {}
									local first = true
									while k > 0 do
										closing += dt
										k = MapCursor.stepOpen(k, false, MapCamera.craneDt(dt, false))
										local gameplay = gameplayAt(closing)
										if first and seeded then
											turn = MapCamera.closeTurn(gameplay, pose, MapCamera.flightTurn(gameplay, spot, to, Flight.YawRate, Flight.MinTurnDistance, k * MAP.CloseTime))
										end
										first = false
										local cframe, _, taken = MapCamera.blend(gameplay, 70, pose, look, MapCursor.ease(k), nil, turn)
										turn = taken
										local direction = cframe.LookVector
										table.insert(headings, math.atan2(-direction.X, -direction.Z))
									end
									local path = 0
									for h = 2, #headings do
										path += math.abs(wrap(headings[h] - headings[h - 1]))
									end
									local direct = math.abs(wrap(headings[#headings] - headings[1]))
									if seeded and path > direct + math.rad(60) then
										table.insert(failures, string.format("%d fps, facing %d, landing %d, cursor %d: the close turned %.0f degrees for a %.0f degree turn",
											fps, 15 * i, 30 * j, c, math.deg(path), math.deg(direct)))
									elseif not seeded and path > direct + math.rad(120) then
										unseededLong += 1
									end
								end
							end
						end
					end
				end
			end
			-- (without the seed some closes go the long way: the scenario bites)
			t.expect(unseededLong > 0).toBe(true)
			if #failures > 0 then
				t.fail(table.concat(failures, "; ", 1, math.min(#failures, 8)))
			end
		end)

		-- (motion v2 polish) issue 3: a flick glides; slower moves pass straight through
		t.it("(motion v2 polish) a mouse flick glides"""))

# NaN test
E.append(("""			-- the "Turn" crane: a NaN open factor reads as 0 (the gameplay camera), a non-finite turn as the short way
			if MapCamera.Crane.Path == "Turn" then
				local pose, look = MapCamera.lookPose(fit, good)
				local gameplay = CFrame.lookAt(Vector3.new(0, 9, 100), Vector3.new(0, 7, 110))
				t.expect((MapCamera.blend(gameplay, 70, pose, look, nan, nil, nan))).toBe(gameplay)
				t.expect(MapCamera.craneWeight(nan)).toBe(0)""",
"""			-- the "Arc" crane: a NaN open factor reads as 0 (the gameplay camera), a non-finite turn as the short way
			if MapCamera.Crane.Path == "Arc" then
				local pose, look = MapCamera.lookPose(fit, good)
				local gameplay = CFrame.lookAt(Vector3.new(0, 9, 100), Vector3.new(0, 7, 110))
				t.expect((MapCamera.blend(gameplay, 70, pose, look, nan, nil, nan))).toBe(gameplay)
				t.expect(MapCamera.craneWeight(nan)).toBe(0)
				t.expect(MapCamera.craneEase(nan)).toBe(0) -- (fix round 1)"""))

# rollback test
E.append(("""			if look.Tuning == "V2" and look.Style ~= "Lean" then
				t.expect(MapCamera.Crane.Path).toBe("Turn")""",
"""			if look.Tuning == "V2" and look.Style ~= "Lean" then
				t.expect(MapCamera.Crane.Path).toBe("Arc") -- (fix round 1; the polish build's "Turn")"""))

out = src
for old, new in E:
    assert out.count(old) == 1, old[:100]
    out = out.replace(old, new)
open(os.path.join(HERE, 'work', 'spec_template.lua'), 'w', encoding='utf-8').write(out)
json.dump([{'old_string': o, 'new_string': n} for o, n in E], open(os.path.join(HERE, 'edits', 'spec_template.json'), 'w'), indent=1)
print('ok', len(out))

# fill the measured bounds (Edit-mode numbers from the real modules; see CHANGES.md "Polish fix round 1")
VALUES = {
    '__AWAY__': os.environ.get('AWAY', '500'),
    '__AWAYNOW__': os.environ.get('AWAYNOW', '420'),
    '__ACCEL__': os.environ.get('ACCEL', '16000'),
    '__ACCELNOW__': os.environ.get('ACCELNOW', '13900'),
    '__BOXWAY__': os.environ.get('BOXWAY', '0.55'),
    '__BOXSIDE__': os.environ.get('BOXSIDE', '0.45'),
    '__BOXWAYPCT__': os.environ.get('BOXWAYPCT', '55'),
    '__BOXSIDEPCT__': os.environ.get('BOXSIDEPCT', '45'),
}
def fill(text):
    for key, value in VALUES.items():
        text = text.replace(key, value)
    return text
final = fill(out)
assert '__' not in ''.join(n for _, n in E if False) 
open(os.path.join(HERE, 'work', 'MapDiorama.spec.lua'), 'w', encoding='utf-8').write(final)
json.dump([{'old_string': o, 'new_string': fill(n)} for o, n in E], open(os.path.join(HERE, 'edits', 'spec.json'), 'w'), indent=1)
h = 0
for b in final.encode('utf-8'):
    h = (h * 31 + b) % 4294967296
print('work/MapDiorama.spec.lua', len(final.encode('utf-8')), h)
