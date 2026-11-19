--!strict
--[[
	SuperJump/Map/MapDiorama (2026-10-06, Figma "Teleporting") — the stage map's diorama mode:
	  * MapCamera (pure): the overhead shot fits every corner of the stage box into the free screen area (INKWAVE's
	    band: x within ±0.92, y -0.72..0.74), snugly and centred, from behind the own base (own base lower on screen)
	    at every screen shape; the crane blend is exact at both ends; the projection is the engine's perspective; the
	    lean toward the cursor settles; floors / rooftops come from the geometry's tops.
	  * MapCursor.snap's grab lift for the taller markers.
	  * MapView with the designer's marker (the StageMapScreen template's Marker1): one clone per pin standing on
	    its projected ground point, the snap point on its well, greyed when it can't be picked, ON RESPAWN while
	    planned, the base's icon, headshots, key caps per device, the YOU arrow along the facing, hidden behind the
	    lens; the flat panel comes back without a projection.
	  * StageMapScreen's key bar (pure): the segments per device / splatted / teammates, and their layout.
	  * (2026-10-11, user request: "if there is multiple bots like 10 vs 10 u should see them all") a marker for every
	    teammate, built on demand (the base is pin 0, MarkerBase); key caps 1-9 / 0 from KeyText, none past 9 or for
	    pad-less keys; a 10 v 10 team on one spot spreads into readable markers (no overlaps, leader lines down to the
	    ground point, the base on its own spot) at the crowd size; the bar names the key range ([1-9]) and the base on 0.
	  * (2026-10-16, InkShot Teleporting; reference/teleport_inkshot/PLAN.md §4 ★ A, D4, D5, M1) MapCamera Look-to: at
	    every stage and side the view turns toward the cursor and the spot under it comes toward the middle, a touch
	    closer, the stage centre staying near the middle; the springs reach the look the same at any frame rate and
	    spring back to the middle; the crane's settle orbit rides in and eases back without a jump; pitch 55 degrees.
	  * (2026-10-16, motion v2; reference/teleport_inkshot/build/motion_v2/DESIGN.md §7) Look-to V2, the default (the
	    MapCamera LookTuning attribute "V1" = the first Look-to, whose two tests above run only then): the stage tips
	    toward the cursor like the clip (a bank, no yaw; a low cursor steeper) with its centre near the middle at every
	    stage and side; the look glides there in about a quarter of a second at any frame rate and never past it, and
	    back; the response curve; lookRoom keeps every stage-box corner on screen and a parked cursor's floor spot near
	    it at every stage, side and screen shape; a touch drag past the slop moves the look without a jump; the crane
	    carries the tray's roll in and adds none without one; Crane.MaxDt. (fix round 1) The cap slows only the opening
	    crane (craneDt), so after a hitch or at a low frame rate the crane is never further open than the map (no strobe).
	  * (motion v2 polish; motion_v2/CHANGES.md "Polish") V2's crane (Crane.Path "Turn") turns once and smoothly from
	    16 facings at 30 / 60 / 144 fps (no flip toward the own base, no speed step at e 0.85, the roll riding in with
	    craneWeight) and keeps its way round while the stage heading crosses the half-turn; a mouse flick glides at about
	    the clip's stick speed (slewAim) while slower moves pass straight through; the pad's lighter springs keep the map
	    on the stick cursor's ring and stop it with the ring; NaN / inf never reach the look or the crane; with the
	    LookTuning "V1" or LookStyle "Lean" attribute set for a run, the rollback's crane, look and springs match the
	    pre-polish numbers (a fingerprint digest).
	  * (motion v2 polish fix round 1) The crane is Crane.Path "Arc": the look-at crane's framing taken round the lens.
	    From facing the stage's way (within 45 degrees) or sideways, on Tidewater and SpecArena, the stage centre stays
	    on screen from k 0.4, and the whole stage box is in view for at least 55 % (the stage's way) / 45 %
	    (sideways) of the moving open (the "Turn" crane: about 25 %); the turn tests above hold for it (one smooth
	    turn, no flip, no step at e 0.85, the way round kept). A Super Jump launch closes the crane while the
	    flight camera damps toward the landing (CameraConfig.Flight): with MapController's seed (closeTurn of
	    flightTurn) no close goes more than 60 degrees past the direct turn at 30 / 60 / 144 fps (without it some go the
	    long way); closeTurn / flightTurn themselves.
	  * (motion v2 polish 2; motion_v2/CHANGES.md "Polish 2") The crane is Crane.Path "Framed": the look-at crane's framing
	    (the whole stage box in view for at least 65 % (the stage's way) / 60 % (sideways) of the moving open, the look-at
	    crane's own 70-74 %; the stage centre on screen from k 0.4) with a continuous heading and the roll applied once
	    (roll x craneWeight); from 16 facings, gameplay pitch -60..+66, 30 / 60 / 144 fps it turns at most 1300 degrees
	    per second (under 22 degrees a frame at 60 fps) with no speed step at e 0.85; the launch close's way round holds
	    for it. The mouse and the DevBridge cursor drive Look.Mouse (about 60 ms behind a clip-speed cursor, a 3 px jitter
	    under 0.01 degrees), the pad Look.Pad, a touch drag Look's own springs (lookFilter); the DevBridge cursor and a
	    touch drag are not slewed (aimFor); MapController's source feeds the crane's turn back and picks the aim and the
	    springs through them (a source contract).
	  * (motion v2 polish fix round 2; motion_v2/CHANGES.md "Polish fix round 2") A Super Jump launch that comes mid-crane
	    (a peek let go during the charge, damage closing the map, a launch while the crane still opens) never flips the
	    view: seedTurn takes closeTurn's seed only where the switch moves the view no faster than SeedSpeed (600
	    degrees/s) over its frame (the top, just off it, nearly down) and keeps the crane's way otherwise; launches at k
	    0.9..0.3 while closing and 0.5 / 0.8 while opening, at 30 / 60 / 144 fps, turn at most 1500 degrees/s past the
	    flight camera's own turn in every frame (round 1's seed: up to about 26000), and a launch one frame after
	    letting go still closes the short way; MapController takes the seed through seedTurn with the crane it showed
	    before this frame's step (the source contract).
	  * (motion v2 polish 2 fix round 1; motion_v2/CHANGES.md "Polish 2 fix round 1") A gameplay view looking level or up
	    keeps the stage in frame: the "Framed" crane tips an upward view toward the stage pose's pitch by Crane.TipBy of
	    open factor and hands back to the look-at pitch (TipBackFrom..TipBackTo), instead of polish 2's even tip over the
	    whole crane (the stage sank below the bottom edge from about 0 degrees up). The framing test runs at gameplay pitch
	    -12, the respawn pitch (CameraConfig Pitch.Respawn), 0, +10, +20, +30 and +45 (the whole box in view for at least
	    65 % / 60 % of the open, the stage centre on screen from k 0.4); the turns-once test at -60, -12, 0, +10, +20,
	    +30, +45 and +66 (at most 1300 degrees/s, 32000 degrees/s^2), its dense sweep also at +20.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig) -- (polish fix round 1) the flight camera

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Folder = Controllers.MapController
local MapCamera = require(Folder.MapCamera) :: any
local MapCursor = require(Folder.MapCursor) :: any
local MapProjection = require(Folder.MapProjection) :: any
local MapView = require(Folder.MapView) :: any
local StageMapScreen = require(Controllers.UIController.MatchHud.Screens.StageMapScreen) :: any
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local MAP = PlayerConfig.SuperJump.Map
local EPS = 1e-3

local STAGES = {
	{ Name = "Tidewater", MinX = -100, MaxX = 100, MinZ = -176, MaxZ = 176, FloorY = 0, RoofY = 20 },
	{ Name = "SpecArena", MinX = -68, MaxX = 68, MinZ = -100, MaxZ = 100, FloorY = 2, RoofY = 24 },
	{ Name = "Wide", MinX = -220, MaxX = 220, MinZ = -60, MaxZ = 60, FloorY = -4, RoofY = 30 },
}
local DOWNS = { Vector3.zAxis, -Vector3.zAxis, Vector3.xAxis, -Vector3.xAxis }
local ASPECTS = { 16 / 9, 4 / 3, 21 / 9, 19.5 / 9, 9 / 16, 1 }

local function stageOf(entry: any): any
	return { MinX = entry.MinX, MaxX = entry.MaxX, MinZ = entry.MinZ, MaxZ = entry.MaxZ, FloorY = entry.FloorY, RoofY = entry.RoofY }
end

local function marker(): GuiObject?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local screen = if folder ~= nil then folder:FindFirstChild("StageMapScreen") else nil
	local found = if screen ~= nil then screen:FindFirstChild("Marker1", true) else nil
	return if found ~= nil and found:IsA("GuiObject") then found else nil
end

-- (2026-10-11) the overlay name of pin `index`'s marker (the base is pin 0)
local function markerName(index: number): string
	return if index == 0 then "MarkerBase" else "Marker" .. index
end

local function pin(index: number, kind: string, label: string, valid: boolean, status: string?): any
	return {
		Index = index,
		Kind = kind,
		CombatantId = if kind == "Combatant" then index * 10 else nil,
		Label = label,
		Alive = status == nil or status == "" or status == "↑",
		Jumping = status == "↑",
		Status = status or "",
		Valid = valid,
	}
end

-- (motion v2 polish) the rotation between two poses, radians (the atan2 form stays exact for small turns)
local function turnBetween(a: CFrame, b: CFrame): number
	local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = a.Rotation:ToObjectSpace(b.Rotation):GetComponents()
	return math.atan2(Vector3.new(r21 - r12, r02 - r20, r10 - r01).Magnitude / 2, (r00 + r11 + r22 - 1) / 2)
end

-- (motion v2 polish) the world-frame rotation vector (axis x radians) taking a's rotation to b's
local function spinBetween(a: CFrame, b: CFrame): Vector3
	local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = (b.Rotation * a.Rotation:Inverse()):GetComponents()
	local v = Vector3.new(r21 - r12, r02 - r20, r10 - r01) / 2
	local s = v.Magnitude
	if s < 1e-12 then
		return Vector3.zero
	end
	return v * (math.atan2(s, (r00 + r11 + r22 - 1) / 2) / s)
end

-- (motion v2 polish) a gameplay camera behind a player at `spot` facing `headingDeg` (0 = the stage shot's way, away
-- from the own base for Down +Z; 180 = toward the own base), looking 12 degrees down ((polish 2) or `pitchDeg`)
local function gameplayFacing(spot: Vector3, headingDeg: number, pitchDeg: number?): CFrame
	local h = math.rad(headingDeg)
	local p = math.rad(pitchDeg or -12)
	local flat = Vector3.new(-math.sin(h), 0, -math.cos(h))
	local eye = spot + Vector3.new(0, 5, 0) - flat * 11
	return CFrame.lookAt(eye, eye + flat * math.cos(p) + Vector3.new(0, math.sin(p), 0))
end

local function minjerk(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * u * (10 - 15 * u + 6 * u * u)
end

-- (motion v2 polish) 172 numbers of MapCamera's fit, look, springs, poses, crane blends and crane helpers, folded into
-- two sums: with LookTuning "V1" or LookStyle "Lean" set they must match the pre-polish module's (golden, measured on
-- the after/ copy 29477 / 1602042806 through FreshRequire, motion_v2/polish/golden_before.txt)
local GOLDEN = {
	V1 = { 13003.157590700315, 9495.2700827580411 },
	Lean = { 13183.345990240015, 10550.634368302623 },
}
local function fingerprint(): (number, number)
	local values: { number } = {}
	local function push(...: number)
		for _, v in { ... } do
			table.insert(values, v)
		end
	end
	local function pushPose(cframe: CFrame)
		push(cframe:GetComponents())
	end
	local stage = stageOf(STAGES[1])
	local fit = MapCamera.fit(stage, Vector3.zAxis, 16 / 9)
	push(fit.Distance, fit.Shift)
	local goal = MapCamera.lookGoal(fit, Vector2.new(0.8, -0.6))
	push(goal.Yaw, goal.Pitch, goal.Pan.X, goal.Pan.Z, goal.Scale)
	local state = MapCamera.newLook()
	for _ = 1, 10 do
		state = MapCamera.stepLook(state, goal, 1 / 60)
	end
	state = MapCamera.stepLook(state, goal, 0.3)
	push(state.Pose.Yaw, state.Pose.Pitch, state.Pose.Pan.X, state.Pose.Pan.Z, state.Pose.Scale)
	local looked, lookedAt = MapCamera.lookPose(fit, state.Pose, MapCamera.craneOrbit(0.8, nil))
	local leaned, leanedAt = MapCamera.pose(fit, 0.5, -0.3)
	pushPose(looked)
	for _, gameplay in { CFrame.lookAt(Vector3.new(20, 14, 60), Vector3.new(70, 8, 60)), CFrame.lookAt(Vector3.new(0, 9, 139), Vector3.new(0, 7, 160)) } do
		for _, e in { 0.1, 0.5, 0.9 } do
			pushPose((MapCamera.blend(gameplay, 70, looked, lookedAt, e)))
			pushPose((MapCamera.blend(gameplay, 70, leaned, leanedAt, e)))
		end
	end
	push(MapCamera.craneOrbit(0.8, nil), MapCamera.craneOrbit(1, 0.1), MapCamera.craneDt(0.3, true), MapCamera.craneDt(0.3, false))
	local s1, s2 = 0, 0
	for i, v in values do
		s1 += v * (1 + (i % 7) / 7)
		s2 += math.abs(v)
	end
	return s1, s2
end

return function(t: TestKit.Context)
	t.describe("the overhead camera (MapCamera)", function()
		t.it("fits the whole stage into the free screen area from behind the own base", function()
			local failures: { string } = {}
			for _, entry in STAGES do
				local stage = stageOf(entry)
				for _, down in DOWNS do
					for _, aspect in ASPECTS do
						local where = string.format("%s down %s aspect %.2f", entry.Name, tostring(down), aspect)
						local fit = MapCamera.fit(stage, down, aspect)
						local pose = MapCamera.pose(fit, 0, 0)
						local xMax, yMin, yMax = 0, math.huge, -math.huge
						for _, point in MapCamera.corners(stage) do
							local x, y, inFront = MapCamera.project(pose, fit.Fov, aspect, point)
							if not inFront then
								table.insert(failures, where .. ": a corner behind the lens")
							end
							xMax = math.max(xMax, math.abs(x))
							yMin, yMax = math.min(yMin, y), math.max(yMax, y)
						end
						if xMax > MapCamera.FitX + EPS or yMin < MapCamera.FitBottom - EPS or yMax > MapCamera.FitTop + EPS then
							table.insert(failures, string.format("%s: outside the band (x %.3f, y %.3f..%.3f)", where, xMax, yMin, yMax))
						end
						-- snug: one side of the band is reached
						local ySnug = yMax - yMin >= (MapCamera.FitTop - MapCamera.FitBottom) - 0.02
						if not ySnug and xMax < MapCamera.FitX - 0.02 then
							table.insert(failures, string.format("%s: loose (x %.3f, y %.3f..%.3f)", where, xMax, yMin, yMax))
						end
						-- centred up and down in the band
						if math.abs((yMin + yMax) / 2 - (MapCamera.FitBottom + MapCamera.FitTop) / 2) > 0.03 then
							table.insert(failures, string.format("%s: off centre (y %.3f..%.3f)", where, yMin, yMax))
						end
						-- the own base's side lower on the screen, looking down at the pitch
						local centre = Vector3.new((stage.MinX + stage.MaxX) / 2, stage.FloorY, (stage.MinZ + stage.MaxZ) / 2)
						local _, nearY = MapCamera.project(pose, fit.Fov, aspect, centre + down * 30)
						local _, farY = MapCamera.project(pose, fit.Fov, aspect, centre - down * 30)
						if nearY >= farY then
							table.insert(failures, where .. ": the own base is not at the bottom")
						end
						if math.abs(pose.LookVector.Y + math.sin(MapCamera.Pitch)) > EPS then
							table.insert(failures, where .. ": pitch " .. tostring(pose.LookVector.Y))
						end
					end
				end
			end
			if #failures > 0 then
				t.fail(table.concat(failures, "; "))
			end
		end)

		t.it("blends from the gameplay camera and back exactly", function()
			local stage = stageOf(STAGES[1])
			local fit = MapCamera.fit(stage, Vector3.zAxis, 16 / 9)
			local pose, look = MapCamera.pose(fit, 0, 0)
			local gameplay = CFrame.lookAt(Vector3.new(10, 14, 150), Vector3.new(10, 8, 100))
			local start, startFov = MapCamera.blend(gameplay, 70, pose, look, 0)
			t.expect(start).toBe(gameplay)
			t.expect(startFov).toBe(70)
			local finish, finishFov = MapCamera.blend(gameplay, 70, pose, look, 1)
			t.expect(finish).toBe(pose)
			t.expect(finishFov).toBe(MapCamera.Fov)
			local previousY = gameplay.Position.Y
			for _, e in { 0.1, 0.3, 0.5, 0.7, 0.9, 0.99 } do
				local cframe, fov = MapCamera.blend(gameplay, 70, pose, look, e)
				local position = cframe.Position
				t.expect(position.X == position.X and position.Y == position.Y and position.Z == position.Z).toBe(true)
				t.expect(cframe.LookVector.Magnitude).toBeCloseTo(1, EPS)
				-- the lens only climbs, and the field of view narrows toward the telephoto
				t.expect(position.Y >= previousY - EPS).toBe(true)
				previousY = position.Y
				t.expect(fov < 70 and fov > MapCamera.Fov).toBe(true)
			end
			-- nearly there: the orientation lands on the stage pose
			local late = MapCamera.blend(gameplay, 70, pose, look, 0.995)
			t.expect(late.LookVector:Dot(pose.LookVector) > 0.999).toBe(true)
		end)

		t.it("projects like the engine's perspective and drops points behind the lens", function()
			local viewport = Vector2.new(1920, 1080)
			local camera = CFrame.lookAt(Vector3.new(0, 100, 100), Vector3.zero)
			local x, y, inFront = MapCamera.toScreen(camera, 30, viewport, Vector3.zero)
			t.expect(inFront).toBe(true)
			t.expect(x).toBeCloseTo(960, 1e-2)
			t.expect(y).toBeCloseTo(540, 1e-2)
			-- the top edge of a 30-degree view, 141 studs away
			local distance = math.sqrt(100 * 100 + 100 * 100)
			local up = camera.UpVector * (math.tan(math.rad(15)) * distance)
			local _, topY = MapCamera.toScreen(camera, 30, viewport, up)
			t.expect(topY).toBeCloseTo(0, 0.5)
			local _, _, behind = MapCamera.toScreen(camera, 30, viewport, Vector3.new(0, 200, 300))
			t.expect(behind).toBe(false)
		end)

		t.it("leans toward the cursor and settles", function()
			local viewport = Vector2.new(1000, 1000)
			t.expect(MapCamera.leanTarget(nil, viewport)).toBe(Vector2.zero)
			local target = MapCamera.leanTarget(Vector2.new(1000, 550), viewport)
			t.expect(target).toBeCloseTo(Vector2.new(1, 0), EPS)
			local lean = Vector2.zero
			for _ = 1, 120 do
				lean = MapCamera.stepLean(lean, target, 1 / 60)
			end
			t.expect(lean).toBeCloseTo(target, 0.01)
			-- a full lean turns the shot a touch, not around
			local fit = MapCamera.fit(stageOf(STAGES[1]), Vector3.zAxis, 16 / 9)
			local straight = MapCamera.pose(fit, 0, 0)
			local leaned = MapCamera.pose(fit, 1, 0)
			t.expect(straight.LookVector:Dot(leaned.LookVector) > 0.99).toBe(true)
			t.expect(straight.LookVector:Dot(leaned.LookVector) < 0.99999).toBe(true)
		end)

		-- (2026-10-16, InkShot Teleporting; PLAN.md §4 ★ A Look-to, D4 strength, D5 pitch)
		t.it("(Look-to V1) turns toward the cursor and brings the spot under it toward the middle", function()
			local look = MapCamera.Look
			if look.Tuning ~= "V1" then
				t.expect(look.Tuning).toBe("V2") -- (motion v2) the V2 tests below pin today's look
				return
			end
			t.expect(look.Yaw).toBeCloseTo(math.rad(11), EPS)
			t.expect(look.Pitch).toBeCloseTo(math.rad(5), EPS)
			t.expect(look.Pan).toBeCloseTo(0.17, EPS)
			t.expect(look.Zoom).toBeCloseTo(0.04, EPS)
			t.expect(MapCamera.FitX).toBeCloseTo(0.92, EPS) -- the card is gone: the fit keeps its right limit
			t.expect(MapCamera.Pitch).toBeCloseTo(if look.Style == "Lean" then 1.1 else math.rad(55), EPS)
			local viewport = Vector2.new(1920, 1080)
			t.expect(MapCamera.lookTarget(nil, viewport)).toBe(Vector2.zero)
			t.expect(MapCamera.lookTarget(Vector2.new(960, 540), viewport)).toBeCloseTo(Vector2.zero, EPS)
			t.expect(MapCamera.lookTarget(Vector2.new(1920, 0), viewport)).toBeCloseTo(Vector2.new(1, -1), EPS)
			t.expect(MapCamera.lookTarget(Vector2.new(4000, 2000), viewport)).toBeCloseTo(Vector2.new(1, 1), EPS)
			local cursors = {
				Vector2.new(0.8, 0),
				Vector2.new(-0.8, 0),
				Vector2.new(0, 0.8),
				Vector2.new(0, -0.8),
				Vector2.new(0.7, -0.6),
				Vector2.new(-0.9, 0.9),
			}
			for _, entry in STAGES do
				for _, down in DOWNS do
					local fit = MapCamera.fit(stageOf(entry), down, 16 / 9)
					local rest, restLook = MapCamera.lookPose(fit, MapCamera.restLook())
					t.expect((rest.Position - MapCamera.pose(fit, 0, 0).Position).Magnitude < EPS).toBe(true) -- at rest: the fit
					local centre = MapCamera.lookGoal(fit, Vector2.zero)
					t.expect(centre.Yaw == 0 and centre.Pitch == 0 and centre.Pan == Vector3.zero and centre.Scale == 1).toBe(true)
					for _, c in cursors do
						local ground = MapCamera.groundUnder(fit, c.X, c.Y)
						t.expect(ground).never.toBeNil()
						local gx, gy = MapCamera.project(rest, fit.Fov, fit.Aspect, ground)
						t.expect(math.abs(gx - c.X) < 1e-3 and math.abs(gy + c.Y) < 1e-3).toBe(true) -- the ray under the cursor
						local goal = MapCamera.lookGoal(fit, c)
						local pose = MapCamera.lookPose(fit, goal)
						local nx, ny = MapCamera.project(pose, fit.Fov, fit.Aspect, ground)
						local label = string.format("%s down %s cursor %s", entry.Name, tostring(down), tostring(c))
						if nx * nx + ny * ny >= gx * gx + gy * gy then
							t.fail(label .. ": the spot under the cursor did not come toward the middle")
						end
						-- the view turns that way: right for a cursor on the right, steeper for one low on the screen
						if c.X ~= 0 and math.sign(pose.LookVector:Dot(rest.RightVector)) ~= math.sign(c.X) then
							t.fail(label .. ": did not turn toward the cursor")
						end
						if c.Y ~= 0 and math.sign(rest.LookVector.Y - pose.LookVector.Y) ~= math.sign(c.Y) then
							t.fail(label .. ": did not tilt toward the cursor")
						end
						-- a touch closer and a small turn; the stage's centre stays near the middle
						t.expect(goal.Scale < 1 and goal.Scale >= 1 - look.Zoom - EPS).toBe(true)
						t.expect(rest.LookVector:Dot(pose.LookVector) > math.cos(math.rad(16))).toBe(true)
						local cx, cy = MapCamera.project(pose, fit.Fov, fit.Aspect, restLook)
						if math.abs(cx) > 0.5 or math.abs(cy) > 0.5 then
							t.fail(string.format("%s: the stage centre moved to %.2f, %.2f", label, cx, cy))
						end
					end
				end
			end
		end)

		-- (2026-10-16, motion v2: DESIGN.md §2 / §7) the clip's tray tilt
		t.it("(Look-to V2) tips the stage toward the cursor like the clip and keeps its centre near the middle", function()
			local look = MapCamera.Look
			if look.Tuning ~= "V2" then
				t.expect(look.Tuning).toBe("V1")
				return
			end
			t.expect(look.Yaw).toBe(0)
			t.expect(look.Bank).toBeCloseTo(math.rad(17.4), 1e-9)
			t.expect(look.Pitch).toBeCloseTo(math.rad(13), 1e-9)
			t.expect(look.Knee).toBeCloseTo(0.7, 1e-9)
			t.expect(look.Pan).toBeCloseTo(0.09, 1e-9)
			t.expect(look.PanMode).toBe("Screen")
			t.expect(look.Zoom).toBe(0)
			t.expect(look.SpringK).toBe(256)
			t.expect(look.SpringC).toBe(32)
			t.expect(look.Smooth).toBeCloseTo(0.04, 1e-9)
			t.expect(look.TouchRange).toBeCloseTo(0.4, 1e-9)
			t.expect(MapCamera.FitX).toBeCloseTo(0.92, EPS)
			t.expect(MapCamera.Pitch).toBeCloseTo(if look.Style == "Lean" then 1.1 else math.rad(55), EPS)
			local viewport = Vector2.new(1920, 1080)
			t.expect(MapCamera.lookTarget(nil, viewport)).toBe(Vector2.zero)
			t.expect(MapCamera.lookTarget(Vector2.new(960, 540), viewport)).toBeCloseTo(Vector2.zero, EPS)
			t.expect(MapCamera.lookTarget(Vector2.new(1920, 0), viewport)).toBeCloseTo(Vector2.new(1, -1), EPS)
			t.expect(MapCamera.lookTarget(Vector2.new(4000, 2000), viewport)).toBeCloseTo(Vector2.new(1, 1), EPS)
			local cursors = {
				Vector2.new(0.8, 0),
				Vector2.new(-0.8, 0),
				Vector2.new(0, 0.8),
				Vector2.new(0, -0.8),
				Vector2.new(0.7, -0.6),
				Vector2.new(-0.9, 0.9),
			}
			local failures: { string } = {}
			for _, entry in STAGES do
				for _, down in DOWNS do
					local stage = stageOf(entry)
					local fit = MapCamera.fit(stage, down, 16 / 9)
					local room = MapCamera.lookRoom(fit, stage)
					local rest, restLook = MapCamera.lookPose(fit, MapCamera.restLook())
					local fitted = MapCamera.pose(fit, 0, 0)
					local where = string.format("%s down %s", entry.Name, tostring(down))
					if (rest.Position - fitted.Position).Magnitude >= EPS or rest.LookVector:Dot(fitted.LookVector) < 1 - 1e-6 then
						table.insert(failures, where .. ": the rest look is not the fit")
					end
					local centre = MapCamera.lookGoal(fit, Vector2.zero, room)
					if not (centre.Yaw == 0 and centre.Bank == 0 and centre.Pitch == 0 and centre.Pan.Magnitude == 0 and centre.Scale == 1) then
						table.insert(failures, where .. ": the centre goal is not the rest")
					end
					for _, c in cursors do
						local goal = MapCamera.lookGoal(fit, c, room)
						local pose = MapCamera.lookPose(fit, goal)
						local label = string.format("%s cursor %s", where, tostring(c))
						if goal.Yaw ~= 0 or goal.Scale ~= 1 then
							table.insert(failures, label .. ": a yaw or a zoom")
						end
						-- a tray tilt toward the cursor: that side sinks (RightVector tips up for a cursor on the right) and the
						-- view turns that way; a low cursor gives a steeper view
						if c.X ~= 0 and math.sign(pose.RightVector.Y) ~= math.sign(c.X) then
							table.insert(failures, label .. ": did not tip toward the cursor")
						end
						if c.X ~= 0 and math.sign(pose.LookVector:Dot(rest.RightVector)) ~= math.sign(c.X) then
							table.insert(failures, label .. ": did not turn toward the cursor")
						end
						if c.Y ~= 0 and math.sign(rest.LookVector.Y - pose.LookVector.Y) ~= math.sign(c.Y) then
							table.insert(failures, label .. ": did not tilt toward the cursor")
						end
						if rest.LookVector:Dot(pose.LookVector) <= math.cos(math.rad(20)) then
							table.insert(failures, label .. ": turned more than 20 degrees")
						end
						-- the stage's centre stays near the middle: it slides Pan of the half-width the other way, no further
						local cx, cy = MapCamera.project(pose, fit.Fov, fit.Aspect, restLook)
						if math.abs(cx + look.Pan * c.X * room.Pan) >= 0.02 or math.abs(cy) >= 0.1 then
							table.insert(failures, string.format("%s: the stage centre moved to %.3f, %.3f", label, cx, cy))
						end
					end
				end
			end
			if #failures > 0 then
				t.fail(table.concat(failures, "; "))
			end
		end)

		t.it("(Look-to V1) springs to the look in about a third of a second at any frame rate, and back to the middle", function()
			if MapCamera.Look.Tuning ~= "V1" then
				t.expect(MapCamera.Look.Tuning).toBe("V2") -- (motion v2) the V2 glide test below
				return
			end
			local fit = MapCamera.fit(stageOf(STAGES[1]), Vector3.zAxis, 16 / 9)
			local goal = MapCamera.lookGoal(fit, Vector2.new(1, 0.5))
			local function run(fps: number, seconds: number, from: any?, to: any?): any
				local state = from or MapCamera.newLook()
				for _ = 1, math.round(seconds * fps) do
					state = MapCamera.stepLook(state, to or goal, 1 / fps)
				end
				return state
			end
			local slow, fast = run(30, 1 / 3), run(144, 1 / 3) -- 10 and 48 frames
			t.expect(math.abs(slow.Pose.Yaw - fast.Pose.Yaw) < 1e-3).toBe(true)
			local part = slow.Pose.Yaw / goal.Yaw
			t.expect(part > 0.5 and part < 1).toBe(true) -- on its way after a third of a second, not snapped
			local settled = run(60, 1.5)
			t.expect(math.abs(settled.Pose.Yaw - goal.Yaw) < 0.01 * math.abs(goal.Yaw)).toBe(true)
			t.expect(math.abs(settled.Pose.Pitch - goal.Pitch) < 0.01 * math.abs(goal.Pitch)).toBe(true)
			t.expect((settled.Pose.Pan - goal.Pan).Magnitude < 0.01 * goal.Pan.Magnitude + EPS).toBe(true)
			t.expect(math.abs(settled.Pose.Scale - goal.Scale) < 1e-3).toBe(true)
			-- a hitch never throws it past the goal
			local hitch = MapCamera.stepLook(MapCamera.newLook(), goal, 5)
			t.expect(math.abs(hitch.Pose.Yaw) <= math.abs(goal.Yaw) * 1.05).toBe(true)
			-- the cursor gone (a touch drag released): back to the middle
			local back = run(60, 1.5, settled, MapCamera.restLook())
			t.expect(math.abs(back.Pose.Yaw) < 0.01 * math.abs(goal.Yaw)).toBe(true)
			t.expect(math.abs(back.Pose.Scale - 1) < 1e-3).toBe(true)
		end)

		-- (2026-10-16, motion v2) one-pole (Smooth 0.04 s) into critically damped springs (k 256, c 32)
		t.it("(Look-to V2) glides to the look in about a quarter of a second at any frame rate, never past it, and back to the middle", function()
			if MapCamera.Look.Tuning ~= "V2" then
				t.expect(MapCamera.Look.Tuning).toBe("V1")
				return
			end
			local fit = MapCamera.fit(stageOf(STAGES[1]), Vector3.zAxis, 16 / 9)
			local goal = MapCamera.lookGoal(fit, Vector2.new(1, 0.5))
			t.expect(goal.Bank > math.rad(14)).toBe(true)
			local function run(fps: number, seconds: number, from: any?, to: any?): any
				local state = from or MapCamera.newLook()
				for _ = 1, math.round(seconds * fps) do
					state = MapCamera.stepLook(state, to or goal, 1 / fps)
				end
				return state
			end
			local function part(state: any): number
				return state.Pose.Bank / goal.Bank
			end
			-- the same at any frame rate
			for _, seconds in { 1 / 6, 1 / 3 } do
				local slow, fast = run(30, seconds), run(144, seconds)
				t.expect(math.abs(slow.Pose.Bank - fast.Pose.Bank) < 1e-3).toBe(true)
			end
			-- a soft start, on its way after a sixth of a second, nearly there after a third
			local first = part(run(60, 1 / 60))
			t.expect(first > 0 and first < 0.03).toBe(true)
			local sixth = part(run(60, 1 / 6))
			t.expect(sixth > 0.5 and sixth < 0.75).toBe(true)
			local third = part(run(60, 1 / 3))
			t.expect(third > 0.88 and third < 0.98).toBe(true)
			-- within 1 % by frame 36 at 60 fps, and never past the goal
			local state = MapCamera.newLook()
			local peak = 0
			local within: number? = nil
			for frame = 1, 120 do
				state = MapCamera.stepLook(state, goal, 1 / 60)
				local done = part(state)
				peak = math.max(peak, done)
				if within == nil and math.abs(done - 1) < 0.01 then
					within = frame
				end
			end
			t.expect(within ~= nil and within <= 36).toBe(true)
			t.expect(peak <= 1 + 1e-4).toBe(true)
			local settled = run(60, 1.5)
			t.expect(math.abs(settled.Pose.Pitch - goal.Pitch) < 0.01 * math.abs(goal.Pitch)).toBe(true)
			t.expect((settled.Pose.Pan - goal.Pan).Magnitude < 0.01 * goal.Pan.Magnitude + EPS).toBe(true)
			t.expect(math.abs(settled.Pose.Scale - 1) < 1e-3).toBe(true)
			-- a hitch never throws it past the goal
			local hitch = MapCamera.stepLook(MapCamera.newLook(), goal, 5)
			t.expect(part(hitch) <= 1.05).toBe(true)
			-- the cursor gone (a touch drag released): back to the middle within a second
			local back = run(60, 1, settled, MapCamera.restLook())
			t.expect(math.abs(part(back)) < 0.01).toBe(true)
			t.expect(math.abs(back.Pose.Scale - 1) < 1e-3).toBe(true)
		end)

		-- (2026-10-16, Teleporting M1) the crane's settle
		t.it("settles the crane with a small orbit that rides in and eases back without a jump", function()
			local crane = MapCamera.Crane
			-- (motion v2) a hitch can't jump the crane in V2 (V1 / Lean: uncapped, as before)
			t.expect(crane.MaxDt).toBe(if MapCamera.Look.Tuning == "V2" and MapCamera.Look.Style ~= "Lean" then 1 / 20 else math.huge)
			if MapCamera.Look.Style == "Lean" then
				t.expect(crane.Overshoot).toBe(0) -- the rollback: no settle
				t.expect(MapCamera.craneOrbit(1, nil)).toBe(0)
				return
			end
			local amount = crane.Overshoot
			t.expect(amount).toBeCloseTo(math.rad(3), EPS)
			t.expect(crane.Settle).toBeCloseTo(0.25, EPS)
			t.expect(MapCamera.craneOrbit(0, nil)).toBe(0)
			t.expect(MapCamera.craneOrbit(crane.From, nil)).toBeCloseTo(0, EPS)
			t.expect(MapCamera.craneOrbit(1, nil)).toBeCloseTo(amount, EPS)
			t.expect(MapCamera.craneOrbit(1, 0)).toBeCloseTo(amount, EPS) -- no jump when the crane arrives
			local last = amount
			for i = 1, 10 do
				local now = MapCamera.craneOrbit(1, crane.Settle * i / 10)
				t.expect(now <= last + EPS).toBe(true)
				last = now
			end
			t.expect(MapCamera.craneOrbit(1, crane.Settle)).toBeCloseTo(0, EPS)
			t.expect(MapCamera.craneOrbit(0.4, 3)).toBe(0) -- closing after the settle
			-- flat at both joins (no kink): a small step around them barely moves it
			t.expect(math.abs(MapCamera.craneOrbit(0.99, nil) - amount) < amount * 0.01).toBe(true)
			t.expect(math.abs(MapCamera.craneOrbit(1, 0.0025) - amount) < amount * 0.01).toBe(true)
		end)

		-- (2026-10-16, motion v2, fix round 1) the hitch cap slows only the opening crane: closing, the crane keeps pace
		-- with the map's open factor, so it is never further open than the map (MapController's closed-map throttle skips
		-- frames once that factor is 0; a crane still raised then would strobe with the gameplay view)
		t.it("(motion v2) caps only the opening crane, so it never trails the map's open factor after a hitch", function()
			local maxDt = MapCamera.Crane.MaxDt
			t.expect(MapCamera.craneDt(0.3, false)).toBe(0.3) -- the close takes the whole frame, in every tuning
			t.expect(MapCamera.craneDt(1 / 60, true)).toBe(1 / 60)
			t.expect(MapCamera.craneDt(0.3, true)).toBe(math.min(0.3, maxDt))
			-- MapController's order: the map's factor, then the crane's (it opens only while the map's is > 0 and held)
			local function run(dts: { number }, heldFrames: number): (number, number)
				local open, crane, worst, biggestOpen = 0, 0, 0, 0
				for i, dt in dts do
					local held = i <= heldFrames
					open = MapCursor.stepOpen(open, held, dt)
					local craneOpen = open > 0 and held
					local before = crane
					crane = MapCursor.stepOpen(crane, craneOpen, MapCamera.craneDt(dt, craneOpen))
					worst = math.max(worst, crane - open)
					if craneOpen then
						biggestOpen = math.max(biggestOpen, crane - before)
					end
					if not held and open <= 0 then
						t.expect(crane).toBe(0) -- the crane is down by the frame the map closes
					end
				end
				return worst, biggestOpen
			end
			local function frames(fps: number, seconds: number, hitchAt: number, hitch: number): { number }
				local list: { number } = {}
				for i = 1, math.ceil(fps * seconds) do
					list[i] = if i == hitchAt then hitch else 1 / fps
				end
				return list
			end
			local cases: { { number } } = {
				{ 60, 0, 0, 60 }, -- fps, hitch frame, hitch s, frames held: steady
				{ 60, 63, 0.1, 60 }, { 60, 63, 0.2, 60 }, { 60, 63, 0.3, 60 }, -- a hitch while it closes
				{ 60, 5, 0.3, 60 }, { 60, 5, 0.3, 12 }, -- a hitch while it opens (and a release mid-open)
				{ 30, 33, 0.15, 32 }, { 15, 0, 0, 16 }, { 12, 0, 0, 13 }, { 10, 0, 0, 11 }, -- slow frame rates
			}
			for _, case in cases do
				local fps, at, hitch, held = case[1], case[2], case[3], case[4]
				local worst, biggestOpen = run(frames(fps, 3, at, hitch), held)
				t.expect(worst <= 1e-9).toBe(true)
				-- the opening crane still can't jump: at most Crane.MaxDt's worth per frame
				t.expect(biggestOpen <= math.min(math.max(1 / fps, hitch), maxDt) / MAP.OpenTime + 1e-9).toBe(true)
			end
		end)

		-- (2026-10-16, motion v2) linear to the clip's cursor reach (Knee 0.7), eased to 0.85 at the edge
		t.it("(Look-to V2) response curve", function()
			local s = MapCamera.lookCurve
			if MapCamera.Look.Tuning ~= "V2" then
				t.expect(s(0.5)).toBe(0.5) -- V1: the identity
				t.expect(s(1)).toBe(1)
				return
			end
			t.expect(s(0)).toBe(0)
			t.expect(s(0.5)).toBeCloseTo(0.5, 1e-9)
			t.expect(s(-0.5)).toBeCloseTo(-0.5, 1e-9)
			t.expect(s(0.7)).toBeCloseTo(0.7, 1e-9)
			t.expect(s(1)).toBeCloseTo(0.85, 1e-9)
			t.expect(s(-1)).toBeCloseTo(-0.85, 1e-9)
			t.expect(s(2)).toBeCloseTo(0.85, 1e-9)
			local last = -math.huge
			for i = -100, 100 do
				local v = s(i / 100)
				if v < last then
					t.fail(string.format("not monotonic at %.2f", i / 100))
				end
				last = v
			end
			-- slope 1 into the knee (no kink), flat at the edge
			t.expect(math.abs((s(0.71) - s(0.7)) / 0.01 - 1) < 0.03).toBe(true)
			t.expect(s(1) - s(0.99) < 1e-3).toBe(true)
		end)

		-- (2026-10-16, motion v2) the guard: the slide gives way first, then the turn
		t.it("(Look-to V2) lookRoom keeps every stage corner on screen and a parked cursor's spot near it", function()
			local look = MapCamera.Look
			if look.Tuning ~= "V2" then
				local stage = stageOf(STAGES[1])
				local room = MapCamera.lookRoom(MapCamera.fit(stage, Vector3.zAxis, 16 / 9), stage)
				t.expect(room.Turn == 1 and room.Pan == 1).toBe(true)
				return
			end
			t.expect(look.RoomEdge).toBeCloseTo(0.98, 1e-9)
			t.expect(look.RoomChase).toBe(64)
			t.expect(#MapCamera.RoomCursors).toBe(16)
			local failures: { string } = {}
			local minTurn = math.huge
			local LIVE_LIKE = { 16 / 9, 4 / 3, 21 / 9, 19.5 / 9 }
			for _, entry in STAGES do
				local stage = stageOf(entry)
				local corners = MapCamera.corners(stage)
				for _, down in DOWNS do
					for _, aspect in ASPECTS do
						local where = string.format("%s down %s aspect %.2f", entry.Name, tostring(down), aspect)
						local fit = MapCamera.fit(stage, down, aspect)
						local room = MapCamera.lookRoom(fit, stage)
						if not (room.Turn >= 0 and room.Turn <= 1 and room.Pan >= 0 and room.Pan <= 1) then
							table.insert(failures, string.format("%s: room %s / %s", where, tostring(room.Turn), tostring(room.Pan)))
						end
						minTurn = math.min(minTurn, room.Turn)
						-- every corner on screen at every border cursor
						for _, c in MapCamera.RoomCursors do
							local pose = MapCamera.lookPose(fit, MapCamera.lookGoal(fit, c, room))
							for _, point in corners do
								local x, y, inFront = MapCamera.project(pose, fit.Fov, fit.Aspect, point)
								if not inFront or math.abs(x) > look.RoomEdge + EPS or math.abs(y) > look.RoomEdge + EPS then
									table.insert(failures, string.format("%s cursor %s: a corner at %.3f, %.3f", where, tostring(c), x, y))
								end
							end
						end
						-- a cursor parked on a floor spot keeps it near (5 x 5 grid, px at 1080p)
						local rest = MapCamera.lookPose(fit, MapCamera.restLook())
						for i = 0, 4 do
							for j = 0, 4 do
								local world = Vector3.new(
									stage.MinX + (stage.MaxX - stage.MinX) * (0.05 + 0.225 * i),
									stage.FloorY,
									stage.MinZ + (stage.MaxZ - stage.MinZ) * (0.05 + 0.225 * j)
								)
								local rx, ry, inFront = MapCamera.project(rest, fit.Fov, fit.Aspect, world)
								if inFront then
									local pose = MapCamera.lookPose(fit, MapCamera.lookGoal(fit, Vector2.new(rx, -ry), room))
									local x, y = MapCamera.project(pose, fit.Fov, fit.Aspect, world)
									local chase = 540 * math.sqrt(((x - rx) * fit.Aspect) ^ 2 + (y - ry) ^ 2)
									if chase > look.RoomChase + 0.5 then
										table.insert(failures, string.format("%s spot %d,%d: chased %.1f px", where, i, j, chase))
									end
								end
							end
						end
						-- the live-like layouts take all of it
						if (entry.Name == "Tidewater" or entry.Name == "SpecArena") and math.abs(down.Z) == 1 and table.find(LIVE_LIKE, aspect) ~= nil then
							if room.Turn ~= 1 or room.Pan ~= 1 then
								table.insert(failures, string.format("%s: room %.3f / %.3f, expected all of it", where, room.Turn, room.Pan))
							end
						end
					end
				end
			end
			if minTurn < 0.4 then
				table.insert(failures, string.format("the smallest turn is %.3f", minTurn))
			end
			if #failures > 0 then
				t.fail(table.concat(failures, "; ", 1, math.min(#failures, 12)))
			end
		end)

		-- (2026-10-16, motion v2) touch: the drag past the slop, so nothing jumps when it starts
		t.it("dragTarget follows a touch drag past the slop without a jump", function()
			local start = Vector2.new(1500, 600)
			local function at(dx: number, dy: number, range: number?): Vector2
				return MapCamera.dragTarget(start, start + Vector2.new(dx, dy), 14, range or 432)
			end
			t.expect(at(10, 0)).toBe(Vector2.zero)
			t.expect(at(14, 0)).toBe(Vector2.zero)
			t.expect(at(15, 0)).toBeCloseTo(Vector2.new(1 / 432, 0), 1e-5)
			t.expect(at(230, 0)).toBeCloseTo(Vector2.new(0.5, 0), 1e-5)
			t.expect(at(-446, 0)).toBeCloseTo(Vector2.new(-1, 0), 1e-5)
			t.expect(at(0, 2000)).toBeCloseTo(Vector2.new(0, 1), 1e-5)
			t.expect(at(300, 400)).toBeCloseTo(Vector2.new(0.675, 0.9), 1e-5)
			t.expect(at(300, 400, 0)).toBe(Vector2.zero)
		end)

		-- (2026-10-16, motion v2) the crane carries the stage pose's own roll (rollOf x t), and none without a bank
		t.it("(Look-to V2) the crane rolls the tray in with it and adds no roll to an untilted shot", function()
			local fit = MapCamera.fit(stageOf(STAGES[1]), Vector3.zAxis, 16 / 9)
			local gameplay = CFrame.lookAt(Vector3.new(20, 14, 60), Vector3.new(70, 8, 60)) -- 90 degrees off the map's Down
			local rest, restLook = MapCamera.lookPose(fit, MapCamera.restLook())
			t.expect(math.abs(MapCamera.rollOf(rest)) < 1e-6).toBe(true)
			for _, e in { 0.2, 0.4, 0.6, 0.8 } do
				local cframe = MapCamera.blend(gameplay, 70, rest, restLook, e)
				if math.abs(MapCamera.rollOf(cframe)) >= 1e-3 then
					t.fail(string.format("an untilted shot rolled %.4f at e %.1f", MapCamera.rollOf(cframe), e))
				end
			end
			if MapCamera.Look.Tuning ~= "V2" then
				return
			end
			local tilted, tiltedLook = MapCamera.lookPose(fit, MapCamera.lookGoal(fit, Vector2.new(1, 0)))
			local roll = MapCamera.rollOf(tilted)
			t.expect(roll > 0.3).toBe(true)
			t.expect(MapCamera.blend(gameplay, 70, tilted, tiltedLook, 0)).toBe(gameplay)
			t.expect(MapCamera.blend(gameplay, 70, tilted, tiltedLook, 1)).toBe(tilted)
			-- (polish 2) the "Framed" crane turns the roll in once, by craneWeight (no late lerp closing it again: no twist);
			-- the look-at crane (LookStyle "Lean" with a banked pose) carries it as roll x e
			local turnPath = MapCamera.Crane.Path == "Framed"
			for _, e in { 0.3, 0.5, 0.7 } do
				local cframe = MapCamera.blend(gameplay, 70, tilted, tiltedLook, e)
				local expected = roll * (if turnPath then MapCamera.craneWeight(e) else e)
				if math.abs(MapCamera.rollOf(cframe) - expected) >= 1e-3 then
					t.fail(string.format("rolled %.4f at e %.1f (expected %.4f)", MapCamera.rollOf(cframe), e, expected))
				end
			end
			local late = MapCamera.blend(gameplay, 70, tilted, tiltedLook, if turnPath then MapCursor.ease(0.99) else 0.995)
			local near = if turnPath then 0.9999 else 0.999
			t.expect(late.LookVector:Dot(tilted.LookVector) > near).toBe(true)
			t.expect(late.RightVector:Dot(tilted.RightVector) > near).toBe(true)
		end)

		-- (motion v2 polish) issues 1 + 2: one smooth turn from every facing (no flip toward the own base, no late twist)
		t.it("(motion v2 polish) the crane turns once and smoothly from every facing, with no flip toward the own base and no speed step at e 0.85", function()
			if MapCamera.Crane.Path ~= "Framed" then
				t.expect(MapCamera.Crane.Path).toBe("LookAt") -- V1 / Lean: the look-at crane, unchanged
				return
			end
			local stage = stageOf(STAGES[1])
			local fit = MapCamera.fit(stage, Vector3.zAxis, 16 / 9)
			local room = MapCamera.lookRoom(fit, stage)
			local failures: { string } = {}
			-- MapController's replay (crane open factor, settle, orbit, blend with the turn fed back): open, hold, close,
			-- 16 facings x 3 spots (the own base's end, the middle, a side) x 3 cursors x 30 / 60 / 144 fps, the gameplay
			-- camera looking 60 degrees down to 66 up ((polish 2 fix round 1) also level, +10, +20 and +45: the upward tip
			-- peaks near 1260 deg/s at +66, 1160 at +30)
			local SPOTS = { Vector3.new(0, 4, 150), Vector3.new(0, 4, 0), Vector3.new(80, 4, 60) }
			local CURSORS = { Vector2.zero, Vector2.new(1, 0), Vector2.new(-0.8, -0.6) }
			-- (polish 2) the "Framed" crane keeps the look-at crane's framing, so it tips the view down onto the stage as the
			-- lens starts climbing and turns a sideways view toward it early: about 1060 deg/s at worst (17.7 degrees a frame
			-- at 60 fps; the look-at crane: 9300, and 155 degrees in one frame facing the own base), about 630 facing the
			-- stage's way; a half-turn (facing the own base) swings round evenly at about 960
			local MAX_SPEED = math.rad(1300) -- per second (under 22 degrees a frame at 60 fps)
			local MAX_AWAY = math.rad(800) -- facing the stage shot's way, 12 degrees down (about 630)
			local MAX_ACCEL = math.rad(32000) -- per second squared (about 25400 at worst; the look-at crane: 140k-3M)
			for _, fps in { 30, 60, 144 } do
				local dt = 1 / fps
				local openFrames = math.ceil((MAP.OpenTime + 0.3) * fps)
				for s, spot in SPOTS do
					for i = 0, 15 do
						for _, pitch in { -60, -12, 0, 10, 20, 30, 45, 66 } do
							local gameplay = gameplayFacing(spot, 22.5 * i, pitch)
							for c, cursor in CURSORS do
								local settled = MapCamera.lookGoal(fit, cursor, room)
								local k, since, turn = 0, nil, nil
								local last: CFrame? = nil
								local lastSpin: Vector3? = nil
								local speedPeak, accelPeak = 0, 0
								for frame = 1, openFrames + math.ceil((MAP.CloseTime + 0.05) * fps) do
									local opening = frame <= openFrames
									k = MapCursor.stepOpen(k, opening, MapCamera.craneDt(dt, opening))
									if since ~= nil then
										since += dt
									elseif k >= 1 then
										since = 0
									end
									local pose, look = MapCamera.lookPose(fit, settled, MapCamera.craneOrbit(k, since))
									local cframe, _, taken = MapCamera.blend(gameplay, 70, pose, look, MapCursor.ease(k), nil, turn)
									turn = taken
									if last ~= nil then
										local spin = spinBetween(last :: CFrame, cframe) / dt
										speedPeak = math.max(speedPeak, turnBetween(last :: CFrame, cframe) / dt)
										if lastSpin ~= nil then
											accelPeak = math.max(accelPeak, (spin - (lastSpin :: Vector3)).Magnitude / dt)
										end
										lastSpin = spin
									end
									last = cframe
									if k <= 0 and not opening then
										break
									end
								end
								local where = string.format("%d fps, spot %d, facing %.1f, pitch %d, cursor %d", fps, s, 22.5 * i, pitch, c)
								if speedPeak > (if i == 0 and pitch == -12 then MAX_AWAY else MAX_SPEED) then
									table.insert(failures, string.format("%s: turned %.0f deg/s (%.1f deg in a frame)", where, math.deg(speedPeak), math.deg(speedPeak * dt)))
								end
								if accelPeak > MAX_ACCEL then
									table.insert(failures, string.format("%s: angular acceleration %.0f deg/s^2", where, math.deg(accelPeak)))
								end
							end
						end
					end
				end
			end
			-- no speed step anywhere along the crane (the look-at crane's roll carry and its e > 0.85 lerp closed the
			-- last 15 % twice: x1.9 at e 0.85; (polish 2) "Framed" has no joins at all): the speed sampled densely along the
			-- open factor, a settled tilted tray, the gameplay camera 12 degrees down, 66 up or ((polish 2 fix round 1) the
			-- upward tip and its hand-back) 20 up
			local pose, look = MapCamera.lookPose(fit, MapCamera.lookGoal(fit, Vector2.new(1, 0), room))
			for _, sample in { 0, 45, 90, 135, 180, 1000, 1045, 1090, 1135, 1180, 2000, 2045, 2090, 2135, 2180 } do
				local heading = sample % 1000
				local gameplay = gameplayFacing(Vector3.new(0, 4, 0), heading, if sample >= 2000 then 20 elseif sample >= 1000 then 66 else -12)
				local function at(k: number): CFrame
					return (MapCamera.blend(gameplay, 70, pose, look, MapCursor.ease(k)))
				end
				local delta = 0.0025
				local speeds: { number } = {}
				for j = 0, math.floor(0.98 / delta) do
					local k = 0.01 + j * delta
					table.insert(speeds, turnBetween(at(k), at(k + delta)) / delta)
				end
				local peak, jump = 0, 0
				for j, speed in speeds do
					peak = math.max(peak, speed)
					if j > 1 then
						jump = math.max(jump, math.abs(speed - speeds[j - 1]))
					end
				end
				if jump > 0.03 * peak then
					table.insert(failures, string.format("facing %d (sample %d): the turn speed jumps %.1f %% of its peak between neighbours", heading, sample, jump / peak * 100))
				end
				local k85 = 1 - (2 * 0.15) ^ (1 / 3) / 2 -- e 0.85
				local below = turnBetween(at(k85 - 0.004), at(k85 - 0.002))
				local above = turnBetween(at(k85 + 0.002), at(k85 + 0.004))
				if math.abs(above / below - 1) > 0.1 then
					table.insert(failures, string.format("facing %d (sample %d): the turn speed steps x%.2f at e 0.85", heading, sample, above / below))
				end
			end
			if #failures > 0 then
				t.fail(table.concat(failures, "; ", 1, math.min(#failures, 10)))
			end
		end)

		t.it("(motion v2 polish) the crane keeps its way round while the stage heading crosses the half-turn", function()
			if MapCamera.Crane.Path ~= "Framed" then
				t.expect(MapCamera.Crane.Path).toBe("LookAt")
				return
			end
			local fit = MapCamera.fit(stageOf(STAGES[1]), Vector3.zAxis, 16 / 9)
			-- facing the own base exactly while the cursor sweeps -0.6 -> 0.6 through the open: the tray's bank swings the
			-- stage heading across the half-turn mid-crane
			local gameplay = CFrame.lookAt(Vector3.new(0, 9, 100), Vector3.new(0, 7, 110))
			for _, fps in { 30, 60, 144 } do
				local dt = 1 / fps
				local worst = { 0, 0 } -- with the turn fed back, without
				for run, feed in { true, false } do
					local k, turn = 0, nil
					local last: CFrame? = nil
					for frame = 1, math.ceil(MAP.OpenTime * fps) + 2 do
						k = MapCursor.stepOpen(k, true, MapCamera.craneDt(dt, true))
						local x = -0.6 + 1.2 * math.clamp(frame * dt / MAP.OpenTime, 0, 1)
						local pose, look = MapCamera.lookPose(fit, MapCamera.lookGoal(fit, Vector2.new(x, 0)), MapCamera.craneOrbit(k, nil))
						local cframe, _, taken = MapCamera.blend(gameplay, 70, pose, look, MapCursor.ease(k), nil, if feed then turn else nil)
						turn = taken
						if last ~= nil then
							worst[run] = math.max(worst[run], turnBetween(last :: CFrame, cframe))
						end
						last = cframe
					end
				end
				-- (without the turn fed back the short way flips mid-crane: the scenario does cross the half-turn)
				t.expect(worst[2] > math.rad(90)).toBe(true)
				if worst[1] > math.rad(900) * dt then
					t.fail(string.format("%d fps: %.1f degrees in one frame", fps, math.deg(worst[1])))
				end
			end
		end)

		-- (polish fix round 1) the "Arc" crane keeps the stage in frame while the lens climbs: the polish build's "Turn"
		-- crane looked out over the stage and tipped down late (on screen the stage sank to the bottom edge and back)
		t.it("(motion v2 polish fix) the crane keeps the stage in frame as it climbs from the stage's way or sideways", function()
			if MapCamera.Crane.Path ~= "Framed" then
				t.expect(MapCamera.Crane.Path).toBe("LookAt")
				return
			end
			-- (polish 2) the "Framed" crane's knobs
			local crane = MapCamera.Crane
			t.expect(crane.LeadMax).toBe(4)
			t.expect(crane.BigTurn).toBeCloseTo(math.rad(90), 1e-9)
			t.expect(crane.FullTurn).toBeCloseTo(math.rad(135), 1e-9)
			t.expect(crane.UpFrom).toBeCloseTo(math.rad(-15), 1e-9)
			t.expect(crane.UpTo).toBeCloseTo(math.rad(30), 1e-9)
			-- (polish 2 fix round 1) the upward view's tip and its hand-back to the look-at pitch
			t.expect(crane.TipBy).toBeCloseTo(0.45, 1e-9)
			t.expect(crane.TipSpan).toBeCloseTo(math.rad(90), 1e-9)
			t.expect(crane.TipBackFrom).toBeCloseTo(0.7, 1e-9)
			t.expect(crane.TipBackTo).toBeCloseTo(1.2, 1e-9)
			local failures: { string } = {}
			local dt = 1 / 60
			local aspect = 16 / 9
			-- (polish 2) the look-at crane's own framing: it had the whole box in view in 70-74 % of these frames (the "Turn"
			-- crane 25 %, fix round 1's "Arc" 48-66 %); "Framed" measured 73 % / 67 %
			local GROUPS = {
				{ Name = "the stage's way", Headings = { 0, 22.5, -22.5, 45, -45 }, Box = 0.65 },
				{ Name = "sideways", Headings = { 90, -90 }, Box = 0.6 },
			}
			-- (polish 2 fix round 1) at every common gameplay pitch, level and looking up included (polish 2's even tip: 61 / 52 %
			-- level, 29 % at +10, 21 % and the centre off screen in 150 frames at +20); the tip and hand-back measured
			-- 70.0-74.0 % / 64.0-67.5 % from -12 to +45
			local PITCHES = { -12, CameraConfig.Pitch.Respawn, 0, 10, 20, 30, 45 }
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
				for _, pitch in PITCHES do
					for _, group in GROUPS do
						local boxed, counted = 0, 0
						for s, spot in spots do
							for _, heading in group.Headings do
								for c, cursor in { Vector2.zero, Vector2.new(1, 0) } do
									local gameplay = gameplayFacing(spot, heading, pitch)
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
												table.insert(failures, string.format("%s, pitch %.1f, spot %d, facing %.1f, cursor %d: the stage centre left the screen at k %.2f (%.2f, %.2f)",
													entry.Name, pitch, s, heading, c, k, x, y))
											end
										end
									end
								end
							end
						end
						if boxed / counted < group.Box then
							table.insert(failures, string.format("%s, pitch %.1f, facing %s: the whole stage was in view in %.0f %% of the open (want %.0f %%)",
								entry.Name, pitch, group.Name, boxed / counted * 100, group.Box * 100))
						end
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
			if MapCamera.Crane.Path ~= "Framed" then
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

		-- (polish fix round 2) a Super Jump launch that comes mid-crane (a peek let go during the charge, damage closing the
		-- map, a launch while the crane still opens): MapController asks seedTurn, which takes closeTurn's seed only where
		-- the switch moves the view no faster than SeedSpeed this frame. Fix round 1 always took it, and the other way round
		-- swung the view by 2 pi x the turn's progress in one frame (up to 180 degrees)
		t.it("(motion v2 polish fix 2) a Super Jump launch mid-crane never flips the view", function()
			local stage = stageOf(STAGES[1])
			local fit = MapCamera.fit(stage, Vector3.zAxis, 16 / 9)
			local room = MapCamera.lookRoom(fit, stage)
			local restPose, restLook = MapCamera.lookPose(fit, MapCamera.lookGoal(fit, Vector2.zero, room), 0)
			local facingOwn = gameplayFacing(Vector3.new(0, 4, 0), 180)
			-- the helper, in every tuning
			if MapCamera.Crane.Path == "LookAt" then
				-- V1 / Lean: blend ignores the turn, so the seed is always "taken" (MapController never asks there)
				t.expect(MapCamera.seedTurn(facingOwn, 70, restPose, restLook, 0.5, 1, 1 - 2 * math.pi, 1 / 60)).toBe(1 - 2 * math.pi)
				return
			end
			t.expect(MapCamera.SeedSpeed).toBeCloseTo(math.rad(600), 1e-9)
			local _, _, current = MapCamera.blend(facingOwn, 70, restPose, restLook, 0.5)
			local now = current :: number
			local other = now + (if now > 0 then -2 * math.pi else 2 * math.pi) -- the other way round
			local function seedAt(e: number, kept: number?, seed: number, dt: number): number?
				return MapCamera.seedTurn(facingOwn, 70, restPose, restLook, e, kept, seed, dt)
			end
			t.expect(seedAt(1, now, other, 1 / 60)).toBe(other) -- at the top both ways show the stage pose
			t.expect(seedAt(0, now, other, 1 / 60)).toBe(other) -- down, both show the gameplay view
			t.expect(seedAt(0.5, now, other, 1 / 60)).toBe(now) -- mid-crane the crane keeps its way
			t.expect(seedAt(0.5, now, other, math.huge)).toBe(now) -- a hitch allows at most 1/20 s of SeedSpeed
			t.expect(seedAt(0.5, nil, other, 1 / 60)).toBe(other)
			t.expect(seedAt(0.5, now, 0 / 0, 1 / 60)).toBe(now)
			t.expect(seedAt(1, now, other, 0 / 0)).toBe(other)
			-- MapController's frame order: the launch at k = `at` while the crane closes (let go at the top, the hold settled)
			-- or still opens; craneShown, stepOpen, the settle orbit, the seed once (closeTurn of flightTurn through seedTurn,
			-- or round 1's closeTurn alone), blend with the turn fed back. The gameplay camera stands at the facing, then the
			-- flight camera swings toward the landing
			local Flight = CameraConfig.Flight
			local spot = Vector3.new(0, 4, 0)
			local cursor = Vector2.new(-0.8, -0.6)
			local settled = MapCamera.lookGoal(fit, cursor, room)
			local function wrap(a: number): number
				return a - 2 * math.pi * math.floor((a + math.pi) / (2 * math.pi))
			end
			local function launch(fps: number, facing: number, landing: number, opening: boolean, at: number, roundOne: boolean): (number, number, number, boolean)
				local dt = 1 / fps
				local to = spot + Vector3.new(-math.sin(landing), 0, -math.cos(landing)) * 120
				local function cameraAt(yaw: number, pitch: number, lift: number): CFrame
					local flat = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
					local eye = spot + Vector3.new(0, 5 + lift, 0) - flat * 11
					return CFrame.lookAt(eye, eye + flat * math.cos(pitch) + Vector3.new(0, math.sin(pitch), 0))
				end
				local standing = cameraAt(facing, math.rad(-12), 0)
				local k = if opening then 0 else 1
				local turn: number? = nil
				local function poseAt(open: number): (CFrame, Vector3)
					-- the settle orbit: riding in while it opens; settled (0) after the hold at the top
					return MapCamera.lookPose(fit, settled, if opening then MapCamera.craneOrbit(open, nil) else 0)
				end
				local pose, look = poseAt(k)
				local last, _, taken = MapCamera.blend(standing, 70, pose, look, MapCursor.ease(k), nil, turn)
				turn = taken
				-- before the launch
				while (opening and k < at) or (not opening and (k >= 1 or k > at)) do
					k = MapCursor.stepOpen(k, opening, MapCamera.craneDt(dt, opening))
					pose, look = poseAt(k)
					last, _, taken = MapCamera.blend(standing, 70, pose, look, MapCursor.ease(k), nil, turn)
					turn = taken
				end
				-- the launch and the close
				local worst, path, seconds = 0, 0, 0
				local lastGameplay = standing
				local heading = math.atan2(-last.LookVector.X, -last.LookVector.Z)
				local first = heading
				local seeded = false
				while k > 0 do
					seconds += dt
					local yaw = facing + wrap(landing - facing) * (1 - math.exp(-Flight.YawRate * seconds))
					local pitch = math.rad(-12) + (math.rad(Flight.PitchStart) + math.rad(12)) * (1 - math.exp(-Flight.PitchRate * seconds))
					local gameplay = cameraAt(yaw, pitch, 60 * seconds)
					local shown = k
					k = MapCursor.stepOpen(k, false, MapCamera.craneDt(dt, false))
					pose, look = poseAt(k)
					local cframe = gameplay
					if k > 0 then
						if not seeded then
							seeded = true
							local seed = MapCamera.closeTurn(gameplay, pose, MapCamera.flightTurn(gameplay, spot, to, Flight.YawRate, Flight.MinTurnDistance, k * MAP.CloseTime))
							turn = if roundOne then seed else MapCamera.seedTurn(gameplay, 70, pose, look, MapCursor.ease(shown), turn, seed, dt)
						end
						cframe, _, taken = MapCamera.blend(gameplay, 70, pose, look, MapCursor.ease(k), nil, turn)
						turn = taken
					end
					-- how much faster than the flight camera itself the view turned this frame
					worst = math.max(worst, (turnBetween(last, cframe) - turnBetween(lastGameplay, gameplay)) / dt)
					local looking = math.atan2(-cframe.LookVector.X, -cframe.LookVector.Z)
					path += math.abs(wrap(looking - heading))
					heading = looking
					last, lastGameplay = cframe, gameplay
				end
				return worst, path, math.abs(wrap(heading - first)), seeded
			end
			local failures: { string } = {}
			local roundOneFlips = 0
			-- a frame past the flight camera's own turn: the crane alone peaks near 1100 (a mid-crane launch kept its way);
			-- round 1's seed flipped at 2000-26000
			local LIMIT = math.rad(1500)
			for _, fps in { 30, 60, 144 } do
				for i = 0, 11 do
					local facing = math.rad(15 + 30 * i)
					for j = 0, 11 do
						local landing = math.rad(30 * j)
						for _, start in { { false, 0.9 }, { false, 0.75 }, { false, 0.6 }, { false, 0.45 }, { false, 0.3 }, { true, 0.5 }, { true, 0.8 } } do
							local worst = launch(fps, facing, landing, start[1], start[2], false)
							if worst > LIMIT then
								table.insert(failures, string.format("%d fps, facing %d, landing %d, launch at k %.2f %s: %.0f deg/s past the flight camera",
									fps, 15 + 30 * i, 30 * j, start[2], if start[1] then "opening" else "closing", math.deg(worst)))
							end
							if fps == 60 and launch(fps, facing, landing, start[1], start[2], true) > LIMIT then
								roundOneFlips += 1
							end
						end
						-- a launch one frame after the map was let go is still seeded (the short way)
						local _, path, direct = launch(fps, facing, landing, false, 0.999, false)
						if path > direct + math.rad(60) then
							table.insert(failures, string.format("%d fps, facing %d, landing %d, launch a frame after letting go: the close turned %.0f degrees for a %.0f degree turn",
								fps, 15 + 30 * i, 30 * j, math.deg(path), math.deg(direct)))
						end
					end
				end
			end
			-- (round 1's seed taken mid-crane flips some of these: the scenario bites)
			t.expect(roundOneFlips > 0).toBe(true)
			if #failures > 0 then
				t.fail(table.concat(failures, "; ", 1, math.min(#failures, 8)))
			end
		end)

		-- (motion v2 polish) issue 3: a flick glides; slower moves pass straight through
		t.it("(motion v2 polish) a mouse flick glides at about the clip's stick speed while slower moves pass straight through", function()
			local look = MapCamera.Look
			local target = Vector2.new(0.7, -0.2)
			if look.Tuning ~= "V2" then
				t.expect(look.Slew).toBe(math.huge) -- V1: no slew
				t.expect(MapCamera.slewAim(Vector2.zero, target, 1 / 60)).toBe(target)
				return
			end
			t.expect(look.Slew).toBeCloseTo(2.4, 1e-9)
			-- the step: Slew x dt along the move (a diagonal is no faster), the target itself once within reach
			t.expect(MapCamera.slewAim(Vector2.zero, Vector2.new(1, 0), 0.1)).toBeCloseTo(Vector2.new(0.24, 0), 1e-6)
			t.expect(MapCamera.slewAim(Vector2.zero, Vector2.new(1, 1), 0.1).Magnitude).toBeCloseTo(0.24, 1e-6)
			t.expect(MapCamera.slewAim(Vector2.new(0.5, 0), Vector2.new(0.52, 0), 1 / 60)).toBe(Vector2.new(0.52, 0))
			t.expect(MapCamera.slewAim(Vector2.new(0.5, 0), Vector2.new(-0.5, 0), 0)).toBe(Vector2.new(0.5, 0))
			local stage = stageOf(STAGES[1])
			local fit = MapCamera.fit(stage, Vector3.zAxis, 16 / 9)
			local room = MapCamera.lookRoom(fit, stage)
			-- MapController's order: the cursor, the aim (aimFor: the mouse slews), lookGoal, stepLook with the mouse's springs
			-- ((polish 2) lookFilter: Look.Mouse); the rendered stage pose's turn per second
			local filter = MapCamera.lookFilter("Mouse")
			local function replay(fps: number, seconds: number, cursorAt: (number) -> Vector2, slew: boolean): { { number } }
				local dt = 1 / fps
				local aim = cursorAt(0)
				local state = MapCamera.newLook()
				for _ = 1, 600 do
					state = MapCamera.stepLook(state, MapCamera.lookGoal(fit, aim, room), 1 / 120, filter)
				end
				local last = MapCamera.lookPose(fit, state.Pose)
				local rows: { { number } } = {}
				for frame = 1, math.round(seconds * fps) do
					local cursor = cursorAt(frame * dt)
					aim = if slew then MapCamera.aimFor("Mouse", aim, cursor, dt) else cursor
					state = MapCamera.stepLook(state, MapCamera.lookGoal(fit, aim, room), dt, filter)
					local cframe = MapCamera.lookPose(fit, state.Pose)
					-- time, bank, turn speed, 1 when the slewed aim is the cursor itself
					table.insert(rows, { frame * dt, state.Pose.Bank, turnBetween(last, cframe) / dt, if aim == cursor then 1 else 0 })
					last = cframe
				end
				return rows
			end
			-- a flick from one edge to the other in 0.1 s: about 142 deg/s unslewed, the clip's stick peaks near 36
			local full = look.Bank * MapCamera.lookCurve(1) * room.Turn
			local banks: { [number]: { { number } } } = {}
			for _, fps in { 30, 60, 144, 150 } do
				local rows = replay(fps, 1.6, function(time: number): Vector2
					return Vector2.new(-1 + 2 * minjerk(time / 0.1), 0)
				end, true)
				banks[fps] = rows
				local peak, part99 = 0, nil
				for _, row in rows do
					peak = math.max(peak, row[3])
					local part = (row[2] + full) / (2 * full)
					if part > 1 + 1e-4 then
						t.fail(string.format("%d fps: past the goal (%.5f)", fps, part))
					end
					if part99 == nil and part >= 0.99 then
						part99 = row[1]
					end
				end
				if peak > math.rad(45) then
					t.fail(string.format("%d fps: the flick turned %.1f deg/s", fps, math.deg(peak)))
				end
				t.expect(part99 ~= nil and (part99 :: number) <= 1.2).toBe(true)
			end
			-- the same glide at any frame rate (30 vs 150 fps at the shared frame times)
			local worstGap = 0
			for n, row in banks[30] do
				worstGap = math.max(worstGap, math.abs(row[2] - banks[150][n * 5][2]))
			end
			t.expect(worstGap < math.rad(1)).toBe(true)
			-- a move at or under the clip's speed passes straight through (the aim is the cursor every frame), so it
			-- lands as fast as without the slew
			for _, move in { { 0.3, 0.3 }, { 0.5, 0.4 } } do
				for _, fps in { 30, 60, 144 } do
					local function cursorAt(time: number): Vector2
						return Vector2.new(move[1] * minjerk(time / move[2]), 0)
					end
					local slewed, plain = replay(fps, 1, cursorAt, true), replay(fps, 1, cursorAt, false)
					for n, row in slewed do
						if row[4] ~= 1 or row[2] ~= plain[n][2] then
							t.fail(string.format("%.1f in %.1f s at %d fps: slowed at frame %d", move[1], move[2], fps, n))
							break
						end
					end
				end
			end
		end)

		-- (motion v2 polish) issue 4: the pad's stick cursor is already smooth
		t.it("(motion v2 polish) the pad's lighter springs keep the map on the stick cursor's ring and stop it with the ring", function()
			local look = MapCamera.Look
			if look.Tuning ~= "V2" then
				t.expect(look.Pad).toBeNil() -- V1: the pad springs like the mouse
				return
			end
			local pad = look.Pad :: any
			t.expect(pad.SpringK).toBe(1024)
			t.expect(pad.SpringC).toBe(64) -- critically damped (omega 32)
			t.expect(pad.Smooth).toBe(0)
			local stage = stageOf(STAGES[1])
			local fit = MapCamera.fit(stage, Vector3.zAxis, 16 / 9)
			local room = MapCamera.lookRoom(fit, stage)
			local viewport = Vector2.new(1920, 1080)
			-- the right stick full right for 0.6 s from the screen centre (MapCursor.stepStick: 1.5 units/s), then released
			local function replay(fps: number, filter: any?): (number, number, number)
				local dt = 1 / fps
				local ring = Vector2.new(960, 540)
				local aim = Vector2.zero
				local state = MapCamera.newLook()
				local trail, past, settledAfter = 0, 0, nil
				local banks: { { number } } = {}
				for frame = 1, math.round(1.6 * fps) do
					local moving = frame * dt <= 0.6 + 1e-9
					local x, y = MapCursor.stepStick(ring.X, ring.Y, if moving then Vector2.new(1, 0) else Vector2.zero, dt, viewport.X, viewport.Y)
					ring = Vector2.new(x, y)
					local cursor = MapCamera.lookTarget(ring, viewport)
					aim = MapCamera.slewAim(aim, cursor, dt)
					state = MapCamera.stepLook(state, MapCamera.lookGoal(fit, aim, room), dt, filter)
					local ringBank = look.Bank * MapCamera.lookCurve(cursor.X) * room.Turn
					if moving then
						trail = math.max(trail, math.abs(ringBank - state.Pose.Bank))
					end
					past = math.max(past, state.Pose.Bank - ringBank)
					table.insert(banks, { frame * dt, state.Pose.Bank, ringBank })
				end
				local final = banks[#banks][3]
				for n = #banks, 1, -1 do
					if banks[n][1] <= 0.6 + 1e-9 or math.abs(banks[n][2] - final) > math.rad(0.1) then
						settledAfter = banks[math.min(n + 1, #banks)][1] - 0.6
						break
					end
				end
				return trail, settledAfter or 0, past
			end
			for _, fps in { 30, 60, 144 } do
				local trail, settle, past = replay(fps, pad)
				if trail > math.rad(2) then
					t.fail(string.format("%d fps: the map trails the ring by %.2f degrees", fps, math.deg(trail)))
				end
				if settle > 0.15 then
					t.fail(string.format("%d fps: still gliding %.3f s after the stick stopped", fps, settle))
				end
				t.expect(past <= 1e-4).toBe(true) -- never past the ring
				-- Look's own one-pole + springs on the same stick (the double smoothing; the mouse's before polish 2, a touch
				-- drag's now): about 4 degrees, 0.32 s
				local mouseTrail, mouseSettle = replay(fps, nil)
				t.expect(mouseTrail > trail and mouseSettle > 0.25).toBe(true)
			end
		end)

		-- (motion v2 polish) issue 5
		t.it("(motion v2 polish) NaN and inf never reach the look or the crane", function()
			local fit = MapCamera.fit(stageOf(STAGES[1]), Vector3.zAxis, 16 / 9)
			local nan, inf = 0 / 0, math.huge
			local function isFinite(v: number): boolean
				return v == v and math.abs(v) < math.huge
			end
			local function finitePose(pose: any): boolean
				for _, v in { pose.Yaw, pose.Bank or 0, pose.Pitch, pose.Pan.X, pose.Pan.Y, pose.Pan.Z, pose.Scale } do
					if not isFinite(v) then
						return false
					end
				end
				return true
			end
			local function finiteState(state: any): boolean
				return finitePose(state.Pose) and finitePose(state.Velocity) and (state.Aim == nil or finitePose(state.Aim))
			end
			-- a non-finite target reads as the middle
			local middle = MapCamera.lookGoal(fit, Vector2.zero)
			for _, bad in { Vector2.new(nan, 0), Vector2.new(0, nan), Vector2.new(inf, -inf), Vector2.new(nan, inf) } do
				local goal = MapCamera.lookGoal(fit, bad, { Turn = nan, Pan = nan })
				t.expect(finitePose(goal)).toBe(true)
				t.expect(goal.Bank == middle.Bank and goal.Pitch == middle.Pitch and goal.Pan == middle.Pan and goal.Scale == middle.Scale).toBe(true)
			end
			-- the springs: a non-finite goal, dt or state
			local good = MapCamera.lookGoal(fit, Vector2.new(0.5, 0.2))
			local state = MapCamera.newLook()
			for _ = 1, 10 do
				state = MapCamera.stepLook(state, good, 1 / 60)
			end
			local bad = { Yaw = nan, Bank = inf, Pitch = -inf, Pan = Vector3.new(nan, 0, inf), Scale = nan }
			for _, choice in { false, MapCamera.Look.Pad or false, MapCamera.Look.Mouse or false } do
				local filter = if choice then choice else nil
				t.expect(finiteState(MapCamera.stepLook(state, bad, 1 / 60, filter))).toBe(true)
				for _, dt in { nan, inf, -inf } do
					local after = MapCamera.stepLook(state, good, dt, filter)
					t.expect(finiteState(after)).toBe(true)
					t.expect(after.Pose.Bank).toBe(state.Pose.Bank) -- dt reads as 0: nothing moves
				end
				t.expect(finiteState(MapCamera.stepLook({ Pose = bad, Velocity = bad, Aim = bad }, good, 1 / 60, filter))).toBe(true)
			end
			-- the crane's step
			for _, dt in { nan, inf, -inf } do
				t.expect(MapCamera.craneDt(dt, true)).toBe(0)
				t.expect(MapCamera.craneDt(dt, false)).toBe(0)
			end
			-- the slewed aim (V1 hands the target through; lookGoal reads it as the middle)
			local aimed = MapCamera.slewAim(Vector2.new(nan, inf), Vector2.new(nan, 0.5), nan)
			t.expect(finitePose(MapCamera.lookGoal(fit, aimed))).toBe(true)
			if MapCamera.Look.Tuning == "V2" then
				t.expect(isFinite(aimed.X) and isFinite(aimed.Y)).toBe(true)
				t.expect(MapCamera.slewAim(Vector2.new(0.2, 0), Vector2.new(1, 0), -1)).toBe(Vector2.new(0.2, 0))
			end
			-- (polish 2) the DevBridge cursor and a touch drag hand a non-finite target through (lookGoal reads it as the middle)
			for _, source in { "Dev", "Touch", "Mouse", "Pad" } do
				t.expect(finitePose(MapCamera.lookGoal(fit, MapCamera.aimFor(source, Vector2.zero, Vector2.new(nan, inf), 1 / 60)))).toBe(true)
			end
			-- the "Framed" crane: a NaN open factor reads as 0 (the gameplay camera), a non-finite turn as the short way
			if MapCamera.Crane.Path == "Framed" then
				local pose, look = MapCamera.lookPose(fit, good)
				local gameplay = CFrame.lookAt(Vector3.new(0, 9, 100), Vector3.new(0, 7, 110))
				t.expect((MapCamera.blend(gameplay, 70, pose, look, nan, nil, nan))).toBe(gameplay)
				t.expect(MapCamera.craneWeight(nan)).toBe(0)
				local mid, fov, turn = MapCamera.blend(gameplay, 70, pose, look, 0.5, nil, inf)
				local _, short = MapCamera.blend(gameplay, 70, pose, look, 0.5)
				for _, v in { mid:GetComponents() } do
					t.expect(isFinite(v)).toBe(true)
				end
				t.expect(isFinite(fov) and isFinite(turn :: number)).toBe(true)
				t.expect(short).toBe(fov)
			end
		end)

		-- (motion v2 polish) the rollbacks: LookTuning "V1" / LookStyle "Lean" are bit for bit the pre-polish camera
		t.it("(motion v2 polish) the V1 and Lean rollbacks keep the pre-polish crane, look and springs", function()
			local look = MapCamera.Look
			if look.Tuning == "V2" and look.Style ~= "Lean" then
				t.expect(MapCamera.Crane.Path).toBe("Framed") -- (polish 2; fix round 1's "Arc", the polish build's "Turn")
				t.expect(look.Slew).toBeCloseTo(2.4, 1e-9)
				t.expect(look.Pad ~= nil).toBe(true)
				t.expect(look.Mouse ~= nil).toBe(true) -- (polish 2)
				return
			end
			t.expect(MapCamera.Crane.Path).toBe("LookAt")
			if look.Tuning == "V1" then
				t.expect(look.Mouse).toBeNil() -- (polish 2) V1: every source on Look's own springs
			end
			local golden = if look.Tuning == "V1" and look.Style ~= "Lean"
				then GOLDEN.V1
				elseif look.Style == "Lean" and look.Tuning == "V2" then GOLDEN.Lean
				else nil
			if golden == nil then
				return -- both attributes at once: not pinned
			end
			local s1, s2 = fingerprint()
			if math.abs(s1 - golden[1]) > 1e-6 or math.abs(s2 - golden[2]) > 1e-6 then
				t.fail(string.format("%s / %s: fingerprint %.12f / %.12f, expected %.12f / %.12f", look.Tuning, look.Style, s1, s2, golden[1], golden[2]))
			end
		end)

		-- (polish 2) item C / D: the mouse's stiffer springs, the DevBridge cursor not slewed
		t.it("(motion v2 polish 2) the mouse's springs follow the cursor about 60 ms behind and hide a 3 px jitter; the DevBridge cursor is not slewed", function()
			local look = MapCamera.Look
			local reach = Vector2.new(1, 0)
			local slewed = MapCamera.slewAim(Vector2.zero, reach, 1 / 60)
			-- every tuning: a touch drag and the DevBridge cursor (Studio captures) go straight through; the mouse and the stick
			-- slew (V1: slewAim hands the target through as well)
			t.expect(MapCamera.aimFor("Dev", Vector2.zero, reach, 1 / 60)).toBe(reach)
			t.expect(MapCamera.aimFor("Touch", Vector2.zero, reach, 1 / 60)).toBe(reach)
			t.expect(MapCamera.aimFor("Mouse", Vector2.zero, reach, 1 / 60)).toBe(slewed)
			t.expect(MapCamera.aimFor("Pad", Vector2.zero, reach, 1 / 60)).toBe(slewed)
			t.expect(MapCamera.lookFilter("Touch")).toBeNil()
			if look.Tuning ~= "V2" then
				t.expect(look.Mouse).toBeNil()
				for _, source in { "Mouse", "Pad", "Dev", "Touch" } do
					t.expect(MapCamera.lookFilter(source)).toBeNil() -- V1: Look's own springs for every source
				end
				return
			end
			t.expect(slewed.X < 0.05).toBe(true) -- (V2: the mouse's aim did slew)
			local mouse = look.Mouse :: any
			t.expect(mouse.SpringK).toBe(1024)
			t.expect(mouse.SpringC).toBe(64) -- critically damped (omega 32: 2 / omega = 62.5 ms behind a steady sweep)
			t.expect(mouse.Smooth).toBe(0)
			t.expect(MapCamera.lookFilter("Mouse")).toBe(look.Mouse)
			t.expect(MapCamera.lookFilter("Dev")).toBe(look.Mouse)
			t.expect(MapCamera.lookFilter("Pad")).toBe(look.Pad)
			local stage = stageOf(STAGES[1])
			local fit = MapCamera.fit(stage, Vector3.zAxis, 16 / 9)
			local room = MapCamera.lookRoom(fit, stage)
			-- MapController's mouse path (aimFor, lookGoal, stepLook with the source's springs); rows: time, bank, cursor's bank
			local function replay(fps: number, seconds: number, cursorAt: (number) -> Vector2, filter: any?): { { number } }
				local dt = 1 / fps
				local aim = cursorAt(0)
				local state = MapCamera.newLook()
				for _ = 1, 600 do
					state = MapCamera.stepLook(state, MapCamera.lookGoal(fit, aim, room), 1 / 120, filter)
				end
				local rows: { { number } } = {}
				for frame = 1, math.round(seconds * fps) do
					local cursor = cursorAt(frame * dt)
					aim = MapCamera.aimFor("Mouse", aim, cursor, dt)
					state = MapCamera.stepLook(state, MapCamera.lookGoal(fit, aim, room), dt, filter)
					table.insert(rows, { frame * dt, state.Pose.Bank, MapCamera.lookGoal(fit, cursor, room).Bank })
				end
				return rows
			end
			-- the time shift that best fits the bank to the cursor's own bank (quarter-frame steps, from `from` s on)
			local function lagOf(rows: { { number } }, fps: number, from: number): number
				local best, bestShift = math.huge, 0
				for step = 0, math.round(0.3 * fps * 4) do
					local shift = step / (fps * 4)
					local sum = 0
					for _, row in rows do
						if row[1] >= from then
							local at = (row[1] - shift) * fps
							local i0 = math.floor(at)
							local a, b = rows[i0], rows[i0 + 1]
							if a ~= nil and b ~= nil then
								sum += (row[2] - (a[3] + (b[3] - a[3]) * (at - i0))) ^ 2
							end
						end
					end
					if sum < best then
						best, bestShift = sum, shift
					end
				end
				return bestShift
			end
			-- a clip-speed sweep (0.6 x sin(pi t): 1.9 units/s at the middle, under the slew's 2.4, like the clip's stick cursor):
			-- about 50 ms behind (it was about 150 on Look's own springs)
			local function sweep(time: number): Vector2
				return Vector2.new(0.6 * math.sin(math.pi * time), 0)
			end
			for _, fps in { 30, 60, 144 } do
				local lag = lagOf(replay(fps, 4, sweep, mouse), fps, 1)
				if lag < 0.03 or lag > 0.075 then
					t.fail(string.format("%d fps: the mouse's look is %.0f ms behind the cursor (want 30-75)", fps, lag * 1000))
				end
				t.expect(lagOf(replay(fps, 4, sweep, nil), fps, 1) > 0.12).toBe(true) -- Look's own springs (a touch drag's)
			end
			-- a +-3 px jitter (of 1920) every frame around x 0.3 (the slew passes it): the bank moves under 0.01 degrees (the
			-- cursor's own swing is 0.11)
			for _, fps in { 60, 144 } do
				local amp = 2 * 3 / 1920
				local rows = replay(fps, 2, function(time: number): Vector2
					return Vector2.new(0.3 + (if math.round(time * fps) % 2 == 0 then amp else -amp), 0)
				end, mouse)
				local low, high = math.huge, -math.huge
				for _, row in rows do
					if row[1] >= 1 then
						low, high = math.min(low, row[2]), math.max(high, row[2])
					end
				end
				if high - low > math.rad(0.01) then
					t.fail(string.format("%d fps: a 3 px jitter swings the tray %.4f degrees", fps, math.deg(high - low)))
				end
			end
		end)

		-- (polish 2) MapController itself (not pure): the look's aim and springs come from the source through aimFor /
		-- lookFilter, the crane's turn is fed back every frame and seeded once per Super Jump launch (fix round 2: through
		-- seedTurn, with the crane the player saw before this frame's step). A source contract, read in Edit mode (skipped
		-- where Source can't be read)
		t.it("(motion v2 polish 2) MapController feeds the crane's turn back and picks the look's aim and springs by source", function()
			local ok, source = pcall(function(): string
				return (Folder :: any).Source
			end)
			if not ok or type(source) ~= "string" then
				return
			end
			local function has(text: string): boolean
				return string.find(source, text, 1, true) ~= nil
			end
			for _, text in {
				'return MapCamera.lookTarget(devCursor, viewport), "Dev"',
				'"Touch"',
				'if InputController:GetDevice() == "Gamepad" then "Pad" else "Mouse"',
				"cameraAim = MapCamera.aimFor(source, cameraAim, target, dt)",
				"cameraLook = MapCamera.stepLook(cameraLook, cameraGoal, dt, MapCamera.lookFilter(source))",
				"local cframe, fov, turn = MapCamera.blend(camera.CFrame, camera.FieldOfView, pose, look, MapCursor.ease(cameraK), nil, craneTurn)",
				"local seed = MapCamera.closeTurn(camera.CFrame, pose, launchTurn(camera.CFrame))",
				"local way = MapCamera.seedTurn(camera.CFrame, camera.FieldOfView, pose, look, MapCursor.ease(craneShown), craneTurn, seed, dt)",
				"craneTurn = way",
			} do
				if not has(text) then
					t.fail("MapController no longer has: " .. text)
				end
			end
			-- the turn the blend took is stored right after it (fed back next frame)
			local at = string.find(source, "MapCursor.ease(cameraK), nil, craneTurn)", 1, true)
			local stored = string.find(source, "craneTurn = turn", 1, true)
			t.expect(at ~= nil and stored ~= nil and (stored :: number) > (at :: number) and (stored :: number) - (at :: number) < 80).toBe(true)
			-- (fix round 2) the seed checks the crane shown before this frame's step; round 1's direct seed is gone
			local shown = string.find(source, "local craneShown = cameraK", 1, true)
			local step = string.find(source, "cameraK = MapCursor.stepOpen(cameraK, craneOpen", 1, true)
			t.expect(shown ~= nil and step ~= nil and (shown :: number) < (step :: number)).toBe(true)
			t.expect(has("craneTurn = MapCamera.closeTurn(")).toBe(false)
			-- the old inline choices are gone (one place picks the aim and the springs)
			t.expect(has('if source == "Pad" then MapCamera.Look.Pad else nil')).toBe(false)
			t.expect(has('if source == "Touch" then target else MapCamera.slewAim')).toBe(false)
		end)

		t.it("takes the floors and rooftops from the geometry's tops", function()
			local tops = {}
			for i = 0, 99 do
				table.insert(tops, i / 99 * 20)
			end
			table.insert(tops, 400) -- a stray tall part
			local floorY, roofY = MapCamera.heightRange(tops)
			t.expect(floorY).toBeCloseTo(1, 0.3)
			t.expect(roofY < 25).toBe(true)
			local flatFloor, flatRoof = MapCamera.heightRange({ 5, 5, 5 })
			t.expect(flatFloor).toBe(5)
			t.expect(flatRoof).toBe(9) -- at least 4 studs of box
			local none = MapCamera.heightRange({})
			t.expect(none).toBeNil()
		end)
	end)

	t.describe("diorama pins (MapView with the designer's marker)", function()
		t.it("snaps to a taller marker's well with a grab lift", function()
			local pins = { { Index = 1, X = 500, Y = 500, Visible = true } }
			-- 120 px up: out of reach of the classic grab point (PinAnchorLift above the ground point), on the well's
			t.expect(MapCursor.snap(pins, 500, 380, 1)).toBeNil()
			t.expect(MapCursor.snap(pins, 500, 380, 1, 120)).toBe(1)
			t.expect(MapCursor.snap(pins, 500, 500 - MAP.PinAnchorLift, 1)).toBe(1)
		end)

		t.it("stands a marker on every pin through the overhead camera", function()
			local template = marker()
			if template == nil then
				return -- no Teleporting StageMapScreen in this place
			end
			local host = Instance.new("Folder")
			local picked: { number } = {}
			local view = MapView.new(host, function(index: number)
				table.insert(picked, index)
			end)
			view:SetDiorama(template)
			t.expect(view:IsDiorama()).toBe(true)
			local stage = stageOf(STAGES[1])
			local viewport = Vector2.new(1920, 1080)
			local fit = MapCamera.fit(stage, Vector3.zAxis, viewport.X / viewport.Y)
			local pose = MapCamera.pose(fit, 0, 0)
			local function project(world: Vector3): (number, number, boolean)
				return MapCamera.toScreen(pose, fit.Fov, viewport, world)
			end
			local frame: any = {
				K = 1,
				Viewport = viewport,
				Projection = MapProjection.new({ MinX = -100, MaxX = 100, MinZ = -176, MaxZ = 176 }, Vector3.zAxis, 1),
				Pins = {
					pin(1, "Combatant", "Ally", true),
					pin(2, "Combatant", "Splatted", false, "4"),
					pin(3, "Combatant", "Planned", true),
					pin(0, "Spawn", "BASE", true), -- (2026-10-11) the base is pin 0
				},
				-- (2026-10-11) far enough apart that no marker has to step aside (PinSpread)
				PinWorld = {
					[1] = Vector3.new(-80, 0, 20),
					[2] = Vector3.new(60, 0, -60),
					[3] = Vector3.new(-40, 10, -140),
					[0] = Vector3.new(0, 9.2, 156.8),
				},
				SelfWorld = Vector3.new(10, 0, 60),
				SelfFacing = Vector3.new(1, 0, 0),
				Hover = 1,
				Cursor = Vector2.new(800, 500),
				ShowArc = true,
				TeamColor = Color3.fromRGB(166, 240, 26),
				Marks = {},
				Pads = {},
				Title = "",
				Hint = "",
				ShowHeader = false,
				Planning = false,
				PlannedIndex = 3,
				ServerNow = 0,
				Project = project,
				PinAvatar = { [1] = 156 },
				KeyText = { [0] = "0", [1] = "1", [2] = "2", [3] = "3" },
			}
			view:Update(frame)
			local gui = host:FindFirstChildOfClass("ScreenGui") :: ScreenGui
			local overlay = gui:FindFirstChild("Overlay") :: Instance
			t.expect((gui:FindFirstChild("Panel") :: GuiObject).Visible).toBe(false)
			t.expect((gui:FindFirstChild("Hint") :: GuiObject).Visible).toBe(false)
			for _, index in { 1, 2, 3, 0 } do
				local x, y, visible = view:GetPinScreen(index)
				local px, py = project(frame.PinWorld[index])
				t.expect(visible).toBe(true)
				t.expect(x).toBeCloseTo(px, EPS)
				t.expect(y).toBeCloseTo(py, EPS)
				local group = overlay:FindFirstChild(markerName(index)) :: CanvasGroup
				t.expect(group.Visible).toBe(true)
				-- the marker's foot (its group's bottom centre) on the ground point
				t.expect(group.AnchorPoint).toBe(Vector2.new(0.5, 1))
				-- (UDim offsets are whole pixels)
				t.expect(group.Position.X.Offset).toBeCloseTo(px, 1)
				t.expect(group.Position.Y.Offset).toBeCloseTo(py, 1)
				-- the classic pins stay hidden ((2026-10-11) built on demand: not even made)
				local classic = overlay:FindFirstChild(if index == 0 then "PinBase" else "Pin" .. index) :: GuiObject?
				t.expect(classic == nil or not classic.Visible).toBe(true)
				-- on its own point: no leader line
				local leader = overlay:FindFirstChild(markerName(index) .. "Leader") :: GuiObject
				t.expect(leader.Visible).toBe(false)
			end
			-- grabbed by the well: 97 design px above the foot at 0.8 of the authored size
			t.expect(view:GetGrabLift()).toBeCloseTo(97 * 0.8, 0.01)
			local function body(index: number | string): Instance
				local name = if index == 0 then "MarkerBase" else "Marker" .. index
				return (overlay:FindFirstChild(name) :: Instance):FindFirstChild("Body") :: Instance
			end
			-- the hovered teammate: name, key cap, headshot; in front of the rest
			local ally = body(1)
			t.expect((ally:FindFirstChild("Username") :: TextLabel).Text).toBe("Ally")
			t.expect((ally:FindFirstChild("Key", true) :: TextLabel).Text).toBe("1")
			t.expect(string.find((ally:FindFirstChild("Avatar", true) :: ImageLabel).Image, "id=156", 1, true) ~= nil).toBe(true)
			t.expect((overlay:FindFirstChild("Marker1") :: CanvasGroup).ZIndex > (overlay:FindFirstChild("Marker2") :: CanvasGroup).ZIndex).toBe(true)
			-- splatted: greyed with the countdown in the well
			local splatted = overlay:FindFirstChild("Marker2") :: CanvasGroup
			t.expect(splatted.GroupColor3).never.toBe(Color3.new(1, 1, 1))
			t.expect((body(2):FindFirstChild("Status", true) :: TextLabel).Text).toBe("4")
			-- planned: ON RESPAWN above the name
			t.expect((body(3):FindFirstChild("Tag") :: GuiObject).Visible).toBe(true)
			-- the base: "Base", its icon, no avatar, key 0
			local base = body(0)
			t.expect((base:FindFirstChild("Key", true) :: TextLabel).Text).toBe("0")
			t.expect((base:FindFirstChild("Username") :: TextLabel).Text).toBe("Base")
			t.expect(base:FindFirstChild("HomeRing", true) ~= nil).toBe(true)
			t.expect((base:FindFirstChild("Avatar", true) :: GuiObject).Visible).toBe(false)
			-- YOU: no key cap, the arrow along the facing (+X: screen right with the own base at +Z)
			local you = body("You")
			t.expect((you:FindFirstChild("Username") :: TextLabel).Text).toBe("YOU")
			t.expect((you:FindFirstChild("Keycap") :: GuiObject).Visible).toBe(false)
			local arrow = you:FindFirstChild("Arrow", true) :: GuiObject
			t.expect(math.abs(arrow.Rotation - 90) < 15).toBe(true)
			-- under the pins; its label steps aside when a pin stands on it
			t.expect((overlay:FindFirstChild("MarkerYou") :: CanvasGroup).ZIndex < (overlay:FindFirstChild("Marker2") :: CanvasGroup).ZIndex).toBe(true)
			t.expect((you:FindFirstChild("Username") :: GuiObject).Visible).toBe(true)
			frame.SelfWorld = frame.PinWorld[0]
			view:Update(frame)
			t.expect((you:FindFirstChild("Username") :: GuiObject).Visible).toBe(false)
			frame.SelfWorld = Vector3.new(10, 0, 60)
			-- touch: no key caps
			frame.KeyText = { [0] = "", [1] = "", [2] = "", [3] = "" }
			view:Update(frame)
			t.expect((ally:FindFirstChild("Keycap") :: GuiObject).Visible).toBe(false)
			-- behind the lens: hidden
			frame.PinWorld[1] = pose.Position + pose.LookVector * -50
			view:Update(frame)
			local _, _, shown = view:GetPinScreen(1)
			t.expect(shown).toBe(false)
			-- the hit button picks the pin
			t.expect(ally:FindFirstChild("Hit") ~= nil).toBe(true)
			-- without a projection: the classic panel and pins again
			frame.Project = nil
			frame.PinWorld[1] = Vector3.new(-80, 0, 20)
			view:Update(frame)
			t.expect((gui:FindFirstChild("Panel") :: GuiObject).Visible).toBe(true)
			t.expect((overlay:FindFirstChild("Marker1") :: GuiObject).Visible).toBe(false)
			t.expect((overlay:FindFirstChild("Pin1") :: GuiObject).Visible).toBe(true)
			t.expect(view:GetGrabLift()).toBeNil()
			view:Destroy()
			host:Destroy()
		end)

		-- (2026-10-11, user request: "if there is multiple bots like 10 vs 10 u should see them all")
		t.it("stands a marker on every teammate of a 10 v 10 team and spreads a crowd into readable markers", function()
			local template = marker()
			if template == nil then
				return -- no Teleporting StageMapScreen in this place
			end
			local host = Instance.new("Folder")
			local view = MapView.new(host, function(_index: number) end)
			view:SetDiorama(template)
			local stage = stageOf(STAGES[1])
			local viewport = Vector2.new(1920, 1080)
			local fit = MapCamera.fit(stage, Vector3.zAxis, viewport.X / viewport.Y)
			local pose = MapCamera.pose(fit, 0, 0)
			local function project(world: Vector3): (number, number, boolean)
				return MapCamera.toScreen(pose, fit.Fov, viewport, world)
			end
			-- nine teammates and the base, everyone on the base pad (the match start)
			local spawn = Vector3.new(0, 9.2, 140)
			local pins = { pin(0, "Spawn", "BASE", true) }
			local world: { [number]: Vector3 } = { [0] = spawn }
			local keys: { [number]: string } = { [0] = "0" }
			for index = 1, 9 do
				table.insert(pins, pin(index, "Combatant", "Bot" .. index, true))
				world[index] = spawn
				keys[index] = tostring(index)
			end
			local frame: any = {
				K = 1,
				Viewport = viewport,
				Projection = MapProjection.new({ MinX = -100, MaxX = 100, MinZ = -176, MaxZ = 176 }, Vector3.zAxis, 1),
				Pins = pins,
				PinWorld = world,
				SelfWorld = nil,
				SelfFacing = nil,
				Hover = nil,
				Cursor = nil,
				ShowArc = false,
				TeamColor = Color3.fromRGB(166, 240, 26),
				Marks = {},
				Pads = {},
				Title = "",
				Hint = "",
				ShowHeader = false,
				Planning = false,
				PlannedIndex = nil,
				ServerNow = 0,
				Project = project,
				PinAvatar = {},
				KeyText = keys,
			}
			view:Update(frame)
			local overlay = (host:FindFirstChildOfClass("ScreenGui") :: ScreenGui):FindFirstChild("Overlay") :: Instance
			-- a little smaller with ten pins
			t.expect(MapView.crowdScale(4)).toBe(1)
			t.expect(MapView.crowdScale(10)).toBeCloseTo(0.85, 1e-9)
			t.expect(MapView.crowdScale(20)).toBeCloseTo(0.85, 1e-9)
			local factor = 0.8 * MapView.crowdScale(10)
			t.expect(view:GetGrabLift()).toBeCloseTo(97 * factor, 0.01)
			local gx, gy = project(spawn)
			local feet: { [number]: Vector2 } = {}
			for index = 0, 9 do
				local group = overlay:FindFirstChild(markerName(index)) :: CanvasGroup
				t.expect(group ~= nil and group.Visible).toBe(true) -- built on demand, one per pin
				local x, y, visible = view:GetPinScreen(index)
				t.expect(visible).toBe(true)
				feet[index] = Vector2.new(x, y)
				t.expect((group:FindFirstChild("Key", true) :: TextLabel).Text).toBe(tostring(index))
				local leader = overlay:FindFirstChild(markerName(index) .. "Leader") :: GuiObject
				local dot = overlay:FindFirstChild(markerName(index) .. "Ground") :: GuiObject
				if index == 0 then
					-- the base keeps its own spot
					t.expect(x).toBeCloseTo(gx, EPS)
					t.expect(y).toBeCloseTo(gy, EPS)
					t.expect(leader.Visible).toBe(false)
				else
					-- the others step aside (never below the spot here), a leader line and a dot down to it
					t.expect(y <= gy + EPS).toBe(true)
					t.expect(leader.Visible).toBe(true)
					t.expect(leader.Size.X.Offset).toBeCloseTo((feet[index] - Vector2.new(gx, gy)).Magnitude, 1)
					t.expect(dot.Visible).toBe(true)
					t.expect(dot.Position.X.Offset).toBeCloseTo(gx, 1)
				end
			end
			-- no two markers cover each other (their well + key cap boxes at the authored height stay apart)
			local w, h = 150 * factor, 213 * factor
			for a = 0, 9 do
				for b = a + 1, 9 do
					local d = feet[a] - feet[b]
					if math.abs(d.X) < w - 0.5 and math.abs(d.Y) < h - 0.5 then
						t.fail(string.format("markers %d and %d overlap", a, b))
					end
				end
			end
			-- a 13 v 13 team spread over the stage: 12 markers (10-12 without a key cap), each easing back onto its own point
			for index = 10, 12 do
				table.insert(pins, pin(index, "Combatant", "Bot" .. index, true))
			end
			for index = 1, 12 do
				local column = (index - 1) % 6
				world[index] = Vector3.new(-180 + column * 60, 0, if index <= 6 then -150 else 0)
			end
			view:Update(frame)
			for _ = 1, 2 do
				task.wait(0.3)
				view:Update(frame)
			end
			for index = 1, 12 do
				local x, y, visible = view:GetPinScreen(index)
				local px, py = project(world[index])
				t.expect(visible).toBe(true)
				t.expect(x).toBeCloseTo(px, 1)
				t.expect(y).toBeCloseTo(py, 1)
				t.expect((overlay:FindFirstChild(markerName(index) .. "Leader") :: GuiObject).Visible).toBe(false)
				local keycap = (overlay:FindFirstChild(markerName(index)) :: Instance):FindFirstChild("Keycap", true) :: GuiObject
				t.expect(keycap.Visible).toBe(index <= 9)
			end
			-- on a pad: the d-pad's teammates 1-3 and the base keep a cap, 4-9 have none (the right stick picks them)
			frame.KeyText = { [0] = "↓", [1] = "←", [2] = "↑", [3] = "→", [4] = "", [5] = "", [6] = "", [7] = "", [8] = "", [9] = "" }
			view:Update(frame)
			local function keycapShown(index: number): boolean
				return ((overlay:FindFirstChild(markerName(index)) :: Instance):FindFirstChild("Keycap", true) :: GuiObject).Visible
			end
			t.expect(keycapShown(2)).toBe(true)
			t.expect(keycapShown(0)).toBe(true)
			t.expect(keycapShown(5)).toBe(false)
			-- a pin that leaves hides its marker
			table.remove(pins)
			view:Update(frame)
			t.expect((overlay:FindFirstChild(markerName(12)) :: GuiObject).Visible).toBe(false)
			view:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("the key bar (StageMapScreen)", function()
		local function keyOf(device: string): (string) -> string
			return function(action: string): string
				if action == "Map" then
					return if device == "Gamepad" then "VIEW" else "TAB"
				elseif action == "Jump" then
					return "A"
				end
				-- (2026-10-11) SuperJump1..9 on keys 1-9, the base SuperJump0 on 0; the pad's d-pad has 1-3 and the base
				local index = tonumber(string.match(action, "%d+")) or -1
				if device == "Gamepad" then
					return ({ [0] = "DOWN", [1] = "LEFT", [2] = "UP", [3] = "RIGHT" })[index] or ""
				end
				return if index >= 0 then tostring(index) else ""
			end
		end

		t.it("tells each device how to use the map", function()
			t.expect(StageMapScreen.barText(StageMapScreen.barSegments("KeyboardMouse", false, 3, keyOf("KeyboardMouse"))))
				.toBe("[1] [2] [3] Super Jump to a teammate [0] Base · Point + click a pin · [TAB] Release")
			t.expect(StageMapScreen.barText(StageMapScreen.barSegments("Gamepad", false, 3, keyOf("Gamepad"))))
				.toBe("[←] [↑] [→] Super Jump to a teammate [↓] Base · Right stick + [A] to pick · [VIEW] Release")
			t.expect(StageMapScreen.barText(StageMapScreen.barSegments("Touch", false, 3, keyOf("Touch"))))
				.toBe("Tap a teammate or Base to Super Jump · Tap MAP to close")
			-- one teammate: one key; none: only the base
			t.expect(StageMapScreen.barText(StageMapScreen.barSegments("KeyboardMouse", false, 1, keyOf("KeyboardMouse"))))
				.toBe("[1] Super Jump to your teammate [0] Base · Point + click a pin · [TAB] Release")
			t.expect(StageMapScreen.barText(StageMapScreen.barSegments("KeyboardMouse", false, 0, keyOf("KeyboardMouse"))))
				.toBe("[0] Base · Point + click a pin · [TAB] Release")
			-- (2026-10-11) a 10 v 10 team: one cap names the keys 1-9 (more teammates still stop at 9); the pad keeps its d-pad
			t.expect(StageMapScreen.barText(StageMapScreen.barSegments("KeyboardMouse", false, 9, keyOf("KeyboardMouse"))))
				.toBe("[1-9] Super Jump to a teammate [0] Base · Point + click a pin · [TAB] Release")
			t.expect(StageMapScreen.barText(StageMapScreen.barSegments("KeyboardMouse", false, 12, keyOf("KeyboardMouse"))))
				.toBe("[1-9] Super Jump to a teammate [0] Base · Point + click a pin · [TAB] Release")
			t.expect(StageMapScreen.barText(StageMapScreen.barSegments("KeyboardMouse", false, 4, keyOf("KeyboardMouse"))))
				.toBe("[1-4] Super Jump to a teammate [0] Base · Point + click a pin · [TAB] Release")
			t.expect(StageMapScreen.barText(StageMapScreen.barSegments("Gamepad", false, 9, keyOf("Gamepad"))))
				.toBe("[←] [↑] [→] Super Jump to a teammate [↓] Base · Right stick + [A] to pick · [VIEW] Release")
			t.expect(StageMapScreen.barText(StageMapScreen.barSegments("Touch", false, 9, keyOf("Touch"))))
				.toBe("Tap a teammate or Base to Super Jump · Tap MAP to close")
			-- splatted: plan the respawn's jump (no base)
			t.expect(StageMapScreen.barText(StageMapScreen.barSegments("KeyboardMouse", true, 7, keyOf("KeyboardMouse"))))
				.toBe("[1-7] Plan your Super Jump for the respawn · Point + click a pin · [TAB] Release")
			t.expect(StageMapScreen.barText(StageMapScreen.barSegments("Touch", true, 2, keyOf("Touch"))))
				.toBe("Tap a teammate: you Super Jump there after respawning · Tap MAP to close")
		end)

		t.it("moves the bar up just clear of the HUD's health bar and loadout", function()
			local size = Vector2.new(1000, 84)
			-- PC: the health bar (bottom left) starts 1 px above the bar's bottom edge
			local health = Rect.new(29, 960, 580, 988)
			t.expect(StageMapScreen.barLift(962, 919, size, { health })).toBeCloseTo(961 - 948, 1e-6)
			-- beside it or higher up: no lift
			t.expect(StageMapScreen.barLift(1500, 919, size, { Rect.new(0, 960, 900, 990) })).toBe(0)
			t.expect(StageMapScreen.barLift(962, 800, size, { health })).toBe(0)
			-- a box above the bar never pushes it
			t.expect(StageMapScreen.barLift(962, 919, size, { Rect.new(0, 0, 1920, 120) })).toBe(0)
			-- the largest of several
			local loadout = Rect.new(400, 848, 1520, 1011)
			t.expect(StageMapScreen.barLift(962, 919, size, { health, loadout })).toBeCloseTo(961 - 836, 1e-6)
		end)

		t.it("lays the segments out like the designer's bar", function()
			local segments = StageMapScreen.barSegments("KeyboardMouse", false, 3, keyOf("KeyboardMouse"))
			local function measure(text: string, _height: number): number
				return #text * 20
			end
			local placed, width = StageMapScreen.barLayout(segments, measure)
			t.expect(#placed).toBe(#segments)
			-- the first key cap 34 px in, square; 22 px between key caps, 18 elsewhere
			t.expect(placed[1].X - placed[1].Width / 2).toBe(34)
			t.expect(placed[1].Width).toBe(50)
			t.expect((placed[2].X - placed[2].Width / 2) - (placed[1].X + placed[1].Width / 2)).toBe(22)
			t.expect((placed[4].X - placed[4].Width / 2) - (placed[3].X + placed[3].Width / 2)).toBe(18)
			-- a wide key cap fits its text
			local tab = placed[#placed - 1]
			t.expect(tab.Text).toBe("TAB")
			t.expect(tab.Width).toBe(60 + 15)
			t.expect(width).toBe(placed[#placed].X + placed[#placed].Width / 2 + 34)
		end)
	end)
end
