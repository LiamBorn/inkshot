--!strict
-- Lobby/LobbyPlate (2026-10-12, user: "Create a lobby for when a player loads into the game they will have a little
-- base plate for them to walk around in"): the plate's parts (LobbyPlateService.PlateBuilder), the walker rig and its
-- spawn / bounds rules (LobbyPlateService.Walker), the follow camera (LobbyController.LobbyWalk.WalkCamera), the walk
-- input maths (LobbyWalk) and the touch stick (LobbyWalk.WalkTouch). Pure / unparented instances, Edit mode.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local LobbyPlateConfig = require(ReplicatedStorage.Shared.Config.LobbyPlateConfig)
local Service = ServerScriptService.Server.Services.LobbyPlateService
local PlateBuilder = require(Service.PlateBuilder)
local Walker = require(Service.Walker)
local Lobby = StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController
local LobbyWalk = require(Lobby.LobbyWalk)
local WalkCamera = require(Lobby.LobbyWalk.WalkCamera)
local WalkTouch = require(Lobby.LobbyWalk.WalkTouch)

local CONFIG = LobbyPlateConfig
local EPS = 1e-3

local function near(a: number, b: number, tolerance: number?): boolean
	return math.abs(a - b) <= (tolerance or EPS)
end

local function flatDistance(a: Vector3, b: Vector3): number
	local d = a - b
	return math.sqrt(d.X * d.X + d.Z * d.Z)
end

-- Every BasePart under `root`.
local function partsOf(root: Instance): { BasePart }
	local list: { BasePart } = {}
	for _, item in root:GetDescendants() do
		if item:IsA("BasePart") then
			table.insert(list, item)
		end
	end
	return list
end

return function(t: TestKit.Context)
	t.describe("LobbyPlateConfig", function()
		t.it("floats the plate far past every arena (nobody in a round sees it)", function()
			local maps = ServerStorage:FindFirstChild("Maps")
			t.expect(maps ~= nil).toBe(true)
			for _, map in (maps :: Instance):GetChildren() do
				if map:IsA("Model") then
					local frame, size = map:GetBoundingBox()
					local dx = math.max(0, math.abs(CONFIG.Origin.X - frame.Position.X) - size.X / 2)
					local dz = math.max(0, math.abs(CONFIG.Origin.Z - frame.Position.Z) - size.Z / 2)
					-- at least 1000 studs (horizontally) from the map's box, plate radius included
					t.expect(math.sqrt(dx * dx + dz * dz) - CONFIG.Radius > 1000).toBe(true)
				end
			end
		end)

		t.it("keeps the spawn pad well inside the plate and the bounds just outside it", function()
			t.expect(CONFIG.SpawnRadius + 4 < CONFIG.Radius).toBe(true)
			t.expect(CONFIG.Bounds.Margin > 0 and CONFIG.Bounds.Below > 0 and CONFIG.Bounds.Above > CONFIG.WallHeight).toBe(true)
			t.expect(CONFIG.CollisionGroups.Walker ~= CONFIG.CollisionGroups.Plate).toBe(true)
		end)
	end)

	t.describe("PlateBuilder", function()
		local folders = PlateBuilder.Folders

		t.it("builds a streamed-to-everyone model with its four folders, the floor top at the origin", function()
			local model = PlateBuilder.build(CONFIG)
			t.expect(model.Name).toBe(CONFIG.FolderName)
			t.expect(model.ModelStreamingMode).toBe(Enum.ModelStreamingMode.Persistent)
			for _, name in { folders.Base, folders.Walls, folders.Props, folders.Decor } do
				t.expect(model:FindFirstChild(name) ~= nil).toBe(true)
			end
			local floor = model:FindFirstChild(folders.Base) and (model :: any).Base:FindFirstChild("Floor")
			t.expect(floor ~= nil and floor:IsA("BasePart")).toBe(true)
			t.expect(model.PrimaryPart).toBe(floor)
			local f = floor :: BasePart
			-- an upright cylinder: its X (the axis) is the thickness
			t.expect(near(f.Position.Y + f.Size.X / 2, CONFIG.Origin.Y)).toBe(true)
			t.expect(near(flatDistance(f.Position, CONFIG.Origin), 0)).toBe(true)
			t.expect(near(f.Size.Y, CONFIG.Radius * 2)).toBe(true)
		end)

		t.it("anchors everything; solid parts are the walkers' collider, decoration collides with nothing", function()
			local model = PlateBuilder.build(CONFIG)
			local solidFolders = { [folders.Base] = true, [folders.Walls] = true, [folders.Props] = true }
			for _, part in partsOf(model) do
				t.expect(part.Anchored).toBe(true)
				t.expect(part.CanTouch).toBe(false)
				local folderName = (part.Parent :: Instance).Name
				if solidFolders[folderName] then
					t.expect(part.CanCollide).toBe(true)
					t.expect(part.CollisionGroup).toBe(CONFIG.CollisionGroups.Plate)
				else
					t.expect(folderName).toBe(folders.Decor)
					t.expect(part.CanCollide).toBe(false)
					t.expect(part.CanQuery).toBe(false)
				end
			end
		end)

		t.it("closes the edge with invisible walls on the curb (no way off the plate)", function()
			local model = PlateBuilder.build(CONFIG)
			local walls = partsOf((model :: any).Walls)
			t.expect(#walls).toBe(CONFIG.Segments)
			local covered = 0
			for _, wall in walls do
				t.expect(wall.Transparency).toBe(1)
				t.expect(wall.CanQuery).toBe(false) -- never stops the camera or a ray
				t.expect(near(flatDistance(wall.Position, CONFIG.Origin), CONFIG.Radius - 0.5, 0.01)).toBe(true)
				t.expect(near(wall.Position.Y - wall.Size.Y / 2, CONFIG.Origin.Y, 0.01)).toBe(true)
				t.expect(wall.Size.Y >= CONFIG.WallHeight).toBe(true)
				covered += wall.Size.X
			end
			-- the pieces' lengths go round the circle they stand on (with overlap)
			t.expect(covered >= 2 * math.pi * (CONFIG.Radius - 0.5)).toBe(true)
		end)

		t.it("keeps every solid part on the plate and the spawn pad clear", function()
			local model = PlateBuilder.build(CONFIG)
			for _, folderName in { folders.Base, folders.Props } do
				for _, part in partsOf((model :: any)[folderName]) do
					local reach = math.max(part.Size.X, part.Size.Z) / 2
					if part.Name ~= "Floor" then
						t.expect(flatDistance(part.Position, CONFIG.Origin) - reach <= CONFIG.Radius).toBe(true)
						-- nothing solid stands in the spawn circle (walkers never appear inside a prop)
						t.expect(flatDistance(part.Position, CONFIG.Origin) - reach > CONFIG.SpawnRadius + 2).toBe(true)
					end
				end
			end
		end)

		t.it("turns the ramp so it rises toward the ledge", function()
			local model = PlateBuilder.build(CONFIG)
			local props = (model :: any).Props
			local ramp = props:FindFirstChild("Ramp") :: BasePart
			local ledge = props:FindFirstChild("Ledge") :: BasePart
			t.expect(ramp:IsA("WedgePart")).toBe(true)
			-- a WedgePart rises toward its own +Z; that axis must point at the ledge, and the high end meets it
			local up = ramp.CFrame:VectorToWorldSpace(Vector3.zAxis)
			local toLedge = (ledge.Position - ramp.Position) * Vector3.new(1, 0, 1)
			t.expect(up:Dot(toLedge.Unit) > 0.99).toBe(true)
			local highEnd = ramp.Position + up * ramp.Size.Z / 2
			local ledgeNear = ledge.Position - toLedge.Unit * ledge.Size.Z / 2
			t.expect(near(flatDistance(highEnd, ledgeNear), 0, 0.01)).toBe(true)
			t.expect(near(ramp.Size.Y, ledge.Size.Y)).toBe(true)
		end)

		t.it("lays the same splats on every server (seeded) and keeps them on the plate", function()
			local a = PlateBuilder.splats(CONFIG)
			local b = PlateBuilder.splats(CONFIG)
			t.expect(#a > 0).toBe(true)
			for index, spot in a do
				t.expect(spot.X).toBe(b[index].X)
				t.expect(spot.Z).toBe(b[index].Z)
				t.expect(math.sqrt(spot.X * spot.X + spot.Z * spot.Z) + spot.Size / 2 < CONFIG.Radius).toBe(true)
				t.expect(CONFIG.Colors.Inks[spot.Ink] ~= nil).toBe(true)
			end
		end)

	end)

	t.describe("Walker", function()
		t.it("spawns on the pad, feet on the floor, facing SpawnFacing", function()
			local drop = Walker.feetDrop(CONFIG)
			t.expect(near(drop, CONFIG.Walker.RootSize.Y / 2 + CONFIG.Walker.HipHeight)).toBe(true)
			for _, uv in { { 0, 0 }, { 0.25, 1 }, { 0.6, 0.5 }, { 0.999, 0.999 } } do
				local frame = Walker.spawnFrame(CONFIG, uv[1], uv[2])
				t.expect(flatDistance(frame.Position, CONFIG.Origin) <= CONFIG.SpawnRadius + EPS).toBe(true)
				t.expect(near(frame.Position.Y - drop, CONFIG.Origin.Y)).toBe(true)
				t.expect(near(WalkCamera.yawOf(frame.LookVector, 99), CONFIG.SpawnFacing)).toBe(true)
				t.expect(Walker.inBounds(CONFIG, frame.Position)).toBe(true)
			end
		end)

		t.it("knows when a walker left the plate (off the edge, fallen, flung, NaN)", function()
			local o = CONFIG.Origin
			local b = CONFIG.Bounds
			t.expect(Walker.inBounds(CONFIG, o + Vector3.new(CONFIG.Radius, 3, 0))).toBe(true)
			t.expect(Walker.inBounds(CONFIG, o + Vector3.new(CONFIG.Radius + b.Margin + 1, 3, 0))).toBe(false)
			t.expect(Walker.inBounds(CONFIG, o + Vector3.new(0, -b.Below - 1, 0))).toBe(false)
			t.expect(Walker.inBounds(CONFIG, o + Vector3.new(0, b.Above + 1, 0))).toBe(false)
			t.expect(Walker.inBounds(CONFIG, Vector3.new(0 / 0, 0, 0))).toBe(false)
		end)

		t.it("builds a light rig that only the plate can touch", function()
			local frame = Walker.spawnFrame(CONFIG, 0.3, 0.3)
			local model = Walker.build(CONFIG, { UserId = 123, DisplayName = "Tester", CombatantId = 7 }, frame)
			t.expect(model.Name).toBe("123")
			t.expect(model.ModelStreamingMode).toBe(Enum.ModelStreamingMode.Persistent)
			t.expect(model:GetAttribute(CONFIG.Attributes.UserId)).toBe(123)
			t.expect(model:GetAttribute(CONFIG.Attributes.DisplayName)).toBe("Tester")
			t.expect(model:GetAttribute(CONFIG.Attributes.CombatantId)).toBe(7)
			local root = model.PrimaryPart :: BasePart
			t.expect(root ~= nil and root.Name == "HumanoidRootPart").toBe(true)
			t.expect(root.Anchored).toBe(false)
			t.expect(root.CanQuery).toBe(false)
			t.expect(root.CanTouch).toBe(false)
			t.expect(root.Transparency).toBe(1)
			t.expect(root.CollisionGroup).toBe(CONFIG.CollisionGroups.Walker)
			t.expect(root.CFrame).toBe(frame)
			local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
			t.expect(humanoid.RigType).toBe(Enum.HumanoidRigType.R15)
			t.expect(humanoid.HipHeight).toBe(CONFIG.Walker.HipHeight)
			t.expect(humanoid.WalkSpeed).toBe(CONFIG.Walker.WalkSpeed)
			t.expect(humanoid.DisplayDistanceType).toBe(Enum.HumanoidDisplayDistanceType.None)
			t.expect(humanoid.RequiresNeck).toBe(false)
			t.expect(#model:GetDescendants()).toBe(2) -- nothing else to load or replicate
			model:Destroy()
		end)
	end)

	t.describe("WalkCamera", function()
		local settings = CONFIG.Camera :: any

		t.it("sits behind and above the focus at the set distance, looking at it", function()
			local state = WalkCamera.new(settings, 0)
			WalkCamera.follow(state, Vector3.new(10, 5, -3), 1 / 60)
			local pose, focus = WalkCamera.pose(state)
			t.expect(focus).toBe(Vector3.new(10, 5, -3))
			t.expect(near((pose.Position - focus).Magnitude, settings.Distance)).toBe(true)
			t.expect(pose.Position.Y > focus.Y).toBe(true) -- the default pitch looks down
			t.expect(pose.Position.Z > focus.Z).toBe(true) -- yaw 0 looks along -Z: the camera is on +Z
			t.expect(pose.LookVector:Dot((focus - pose.Position).Unit) > 0.999).toBe(true)
		end)

		t.it("turns right on a drag to the right, looks up on a drag up, and clamps the pitch", function()
			local state = WalkCamera.new(settings, 0)
			local forwardBefore, rightBefore = WalkCamera.basis(state.Yaw)
			WalkCamera.drag(state, 50, 0)
			local forwardAfter = WalkCamera.basis(state.Yaw)
			t.expect(forwardAfter:Dot(rightBefore) > 0).toBe(true) -- the view swung toward the old right
			t.expect(forwardAfter:Dot(forwardBefore) < 1).toBe(true)
			local pitch = state.Pitch
			WalkCamera.drag(state, 0, -10)
			t.expect(state.Pitch > pitch).toBe(true)
			WalkCamera.drag(state, 0, 1e6)
			t.expect(near(state.Pitch, settings.MinPitch)).toBe(true)
			WalkCamera.drag(state, 0, -1e6)
			t.expect(near(state.Pitch, settings.MaxPitch)).toBe(true)
		end)

		t.it("zooms within its limits and pulls in front of anything behind it", function()
			local state = WalkCamera.new(settings, 0)
			WalkCamera.zoom(state, 1e3)
			t.expect(state.Distance).toBe(settings.MaxDistance)
			WalkCamera.zoom(state, -1e3)
			t.expect(state.Distance).toBe(settings.MinDistance)
			WalkCamera.zoom(state, 4)
			t.expect(WalkCamera.pull(state, nil)).toBe(state.Distance)
			t.expect(near(WalkCamera.pull(state, 5), 5 - settings.CollisionPadding)).toBe(true)
			t.expect(WalkCamera.pull(state, 1e3)).toBe(state.Distance)
		end)

		t.it("eases the focus the same at 30 and 150 fps, snaps on a far jump", function()
			local function run(frames: number): Vector3 -- frames over 0.2 s
				local state = WalkCamera.new(settings, 0)
				WalkCamera.follow(state, Vector3.zero, 0.2 / frames)
				for _ = 1, frames do
					WalkCamera.follow(state, Vector3.new(4, 0, 0), 0.2 / frames)
				end
				return state.Focus :: Vector3
			end
			local slow, fast = run(6), run(30)
			t.expect(near(slow.X, fast.X, 0.01)).toBe(true)
			t.expect(slow.X > 3 and slow.X < 4).toBe(true)
			local state = WalkCamera.new(settings, 0)
			WalkCamera.follow(state, Vector3.zero, 1 / 60)
			WalkCamera.follow(state, Vector3.new(100, 0, 0), 1 / 60)
			t.expect(state.Focus).toBe(Vector3.new(100, 0, 0))
		end)

		t.it("round-trips yaw and look", function()
			for _, yaw in { 0, 0.7, -2.1, 3 } do
				local forward = WalkCamera.basis(yaw)
				t.expect(near(WalkCamera.yawOf(forward, 99), yaw)).toBe(true)
			end
			t.expect(WalkCamera.yawOf(Vector3.yAxis, 1.5)).toBe(1.5)
		end)
	end)

	t.describe("LobbyWalk", function()
		local none = { Forward = false, Back = false, Left = false, Right = false }

		t.it("turns keys, sticks and the touch stick into one move of length <= 1", function()
			t.expect(LobbyWalk.moveInput(none, Vector2.zero, Vector2.zero)).toBe(Vector2.zero)
			t.expect(LobbyWalk.moveInput({ Forward = true, Back = false, Left = false, Right = false }, Vector2.zero, Vector2.zero)).toBe(Vector2.new(0, 1))
			local diagonal = LobbyWalk.moveInput({ Forward = true, Back = false, Left = false, Right = true }, Vector2.zero, Vector2.zero)
			t.expect(near(diagonal.Magnitude, 1)).toBe(true)
			t.expect(near(diagonal.X, diagonal.Y)).toBe(true)
			t.expect(LobbyWalk.moveInput(none, Vector2.new(0.5, 0), Vector2.zero)).toBe(Vector2.new(0.5, 0))
			t.expect(near(LobbyWalk.moveInput(none, Vector2.new(1, 0), Vector2.new(0, 1)).Magnitude, 1)).toBe(true)
		end)

		t.it("moves camera-relative: forward is where the camera looks, right is its right", function()
			for _, yaw in { 0, 1.2, -2.5 } do
				local look = CFrame.fromOrientation(-0.3, yaw, 0).LookVector
				local flatLook = (look * Vector3.new(1, 0, 1)).Unit
				local forward = LobbyWalk.worldMove(Vector2.new(0, 1), yaw)
				t.expect(forward:Dot(flatLook) > 0.999).toBe(true)
				local right = LobbyWalk.worldMove(Vector2.new(1, 0), yaw)
				local cameraRight = CFrame.fromOrientation(0, yaw, 0).RightVector
				t.expect(right:Dot(cameraRight) > 0.999).toBe(true)
			end
		end)

		t.it("stands a puppet under its walker's root, upright, facing where the root faces", function()
			local root = CFrame.new(3, 10, -4) * CFrame.Angles(0, 0.8, 0) * CFrame.Angles(0.2, 0, 0.1)
			local frame = LobbyWalk.feetFrame(root, 3)
			t.expect(frame.Position).toBe(Vector3.new(3, 7, -4))
			t.expect(near(frame.UpVector.Y, 1)).toBe(true)
			t.expect(near(WalkCamera.yawOf(frame.LookVector, 0), WalkCamera.yawOf(root.LookVector, 0))).toBe(true)
		end)

		t.it("walks only once the server marked the plate ready", function()
			local container = Instance.new("Folder")
			t.expect(LobbyWalk.plateIn(container)).toBe(nil)
			local plate = Instance.new("Model")
			plate.Name = CONFIG.FolderName
			plate.Parent = container
			t.expect(LobbyWalk.plateIn(container)).toBe(nil)
			plate:SetAttribute(CONFIG.ReadyAttribute, true)
			t.expect(LobbyWalk.plateIn(container)).toBe(plate)
			container:Destroy()
		end)

		t.it("keeps the quest eruption's lobby anchor name (FXController reads InkLobbyStage.PedestalTop)", function()
			t.expect(LobbyWalk.Tuning.FolderName).toBe("InkLobbyStage")
			t.expect(LobbyWalk.Tuning.MarkerName).toBe("PedestalTop")
		end)
	end)

	t.describe("WalkTouch", function()
		t.it("pushes with the thumb's offset, full at the radius, screen-down = backward", function()
			local radius = WalkTouch.Tuning.StickRadius
			t.expect(WalkTouch.push(Vector2.zero, radius)).toBe(Vector2.zero)
			local half = WalkTouch.push(Vector2.new(radius / 2, 0), radius)
			t.expect(near(half.X, 0.5) and near(half.Y, 0)).toBe(true)
			local up = WalkTouch.push(Vector2.new(0, -radius * 3), radius)
			t.expect(near(up.Y, 1) and near(up.X, 0)).toBe(true)
			t.expect(WalkTouch.push(Vector2.new(0, radius), radius).Y < 0).toBe(true)
		end)

		t.it("takes thumbs that land on the left part of the screen only", function()
			local viewport = Vector2.new(1000, 600)
			t.expect(WalkTouch.inStickZone(Vector2.new(100, 500), viewport)).toBe(true)
			t.expect(WalkTouch.inStickZone(Vector2.new(800, 500), viewport)).toBe(false)
			t.expect(WalkTouch.inStickZone(Vector2.new(100, 20), viewport)).toBe(false)
		end)
	end)
end
