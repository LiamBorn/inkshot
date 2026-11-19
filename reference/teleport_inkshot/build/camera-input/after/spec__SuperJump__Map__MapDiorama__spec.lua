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
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)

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
	{ Name = "TestArena", MinX = -68, MaxX = 68, MinZ = -100, MaxZ = 100, FloorY = 2, RoofY = 24 },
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
		t.it("(Look-to) turns toward the cursor and brings the spot under it toward the middle", function()
			local look = MapCamera.Look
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

		t.it("(Look-to) springs to the look in about a third of a second at any frame rate, and back to the middle", function()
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

		-- (2026-10-16, Teleporting M1) the crane's settle
		t.it("settles the crane with a small orbit that rides in and eases back without a jump", function()
			local crane = MapCamera.Crane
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
