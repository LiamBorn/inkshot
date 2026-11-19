--!strict
-- Lobby/LobbyCamera (2026-10-18, user: "Fix the camera movement within the lobby to match how the gameplay looks", then
-- "a user doesnt have a gun equipped in the lobby ... just be free mouse allowing a user to be able to interact with all
-- buttons"): the walkable lobby uses the match camera with a free mouse and unarmed walkers
-- (reference/lobby_camera/CHANGES.md). Menu look in InputProcessor (the Menu context takes the Gameplay look and nothing
-- else), the lobby screen keeps the cursor free, the "Lobby" boom key keeps the third person, the camera pass tag on the
-- plate's invisible wall, LobbyWalk's camera style switch and its spawn-pad pose (= the follow rig at rest), and the
-- unarmed kid pose (KidPoser Unarmed, cleared by PuppetAnimator:Reset). Pure, Edit mode.
-- (2026-11-03, user: "Fix the camera movement in the lobby, have it be a traditional Roblox movement";
-- reference/lobby_camera/roblox/CHANGES.md) The default style is now "Roblox" (Roblox's own camera on the walker's
-- Humanoid; "Match" / "Orbit" are the rollbacks): its focus on the kid's head, its first frame behind a new walker,
-- the lobby's zoom range (the free mouse: no first-person snap) and the touch stick's sinking zone.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local FakeWorld = require(script.Parent.Parent.InputCamera.FakeWorld)

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local LobbyPlateConfig = require(ReplicatedStorage.Shared.Config.LobbyPlateConfig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local InputBindings = require(Controllers.InputController.InputBindings)
local InputProcessor = require(Controllers.InputController.InputProcessor)
local FirstPerson = require(Controllers.CameraController.FirstPerson)
local FollowRig = require(Controllers.CameraController.FollowRig)
local KidPoser = require(ReplicatedStorage.Shared.Characters.KidPoser)
local KidRig = require(ReplicatedStorage.Shared.Characters.KidRig)
local PuppetAnimator = require(ReplicatedStorage.Shared.Characters.PuppetAnimator)
local RigSolver = require(ReplicatedStorage.Shared.Characters.RigSolver)
local ScreenPolicy = require(Controllers.UiScreens.ScreenPolicy)
local LobbyWalk = require(Controllers.LobbyController.LobbyWalk)
local WalkCamera = require(Controllers.LobbyController.LobbyWalk.WalkCamera)
local WalkTouch = require(Controllers.LobbyController.LobbyWalk.WalkTouch)
local PlateBuilder = require(ServerScriptService.Server.Services.LobbyPlateService.PlateBuilder)

type Processor = InputProcessor.InputProcessor

local DT = 1 / 60
local MOUSE = Vector2.new(40, -12)

local function newProcessor(): Processor
	return InputProcessor.new({
		OnAction = function() end,
		OnDevice = function() end,
		OnMove = function() end,
	}, "KeyboardMouse")
end

local function menuProcessor(): Processor
	local processor = newProcessor()
	processor:SetContext("Menu", 0)
	return processor
end

return function(t: TestKit.Context)
	t.describe("Menu look (InputProcessor)", function()
		t.it("takes no look in Menu until it is on, then the same mouse look as Gameplay (the lobby's drags)", function()
			local lobby = menuProcessor()
			lobby:AddMouseDelta(MOUSE)
			t.expect(lobby:ConsumeLookDelta()).toBe(Vector2.zero)
			t.expect(lobby:IsMenuLook()).toBe(false)
			lobby:SetMenuLook(true)
			t.expect(lobby:IsMenuLook()).toBe(true)
			lobby:AddMouseDelta(MOUSE)
			local inLobby = lobby:ConsumeLookDelta()
			local match = newProcessor() -- Gameplay
			match:AddMouseDelta(MOUSE)
			local inMatch = match:ConsumeLookDelta()
			t.expect(inLobby.Magnitude > 0).toBe(true)
			t.expect(inLobby).toBeCloseTo(inMatch, 1e-9)
			t.expect(match:IsMenuLook()).toBe(false) -- Gameplay takes look on its own
		end)

		t.it("turns with the pad's right stick and touch drags too, and switches on no other action", function()
			local lobby = menuProcessor()
			lobby:SetMenuLook(true)
			lobby:SetStick("Right", Vector2.new(1, 0))
			for _ = 1, 30 do
				lobby:Update(DT)
			end
			t.expect(lobby:ConsumeLookDelta().X < 0).toBe(true) -- stick right = turn right (yaw down)
			lobby:SetStick("Right", Vector2.zero)
			for _ = 1, 60 do
				lobby:Update(DT)
			end
			lobby:ConsumeLookDelta()
			lobby:AddVirtualLook(Vector2.new(30, 0))
			t.expect(lobby:ConsumeLookDelta().X < 0).toBe(true)
			for _, action in InputBindings.Actions do
				t.expect(lobby:IsActionEnabled(action)).toBe(InputBindings.IsEnabled("Menu", action))
			end
		end)

		t.it("stops when switched off (dropping the look not consumed) or outside Menu", function()
			local lobby = menuProcessor()
			lobby:SetMenuLook(true)
			lobby:AddMouseDelta(MOUSE)
			lobby:SetMenuLook(false)
			t.expect(lobby:ConsumeLookDelta()).toBe(Vector2.zero)
			lobby:SetMenuLook(true)
			lobby:SetContext("Disabled", 1)
			t.expect(lobby:IsMenuLook()).toBe(false)
			lobby:AddMouseDelta(MOUSE)
			t.expect(lobby:ConsumeLookDelta()).toBe(Vector2.zero)
			lobby:SetContext("Menu", 2)
			t.expect(lobby:IsMenuLook()).toBe(true)
		end)
	end)

	t.describe("Lobby cursor (ScreenPolicy)", function()
		t.it("keeps the cursor free on the lobby screen and every menu over it (all lobby buttons clickable)", function()
			for _, name in {
				"LobbyScreen",
				"WeaponsScreen",
				"InventoryScreen",
				"WeaponShopScreen",
				"MonetizationPackScreen",
				"MapVotingScreen",
				"ResultsScreen",
				"SettingsScreen",
				"EquipScreen",
				"LeaderboardQuestsScreen",
			} do
				t.expect(ScreenPolicy.freesCursor(name)).toBe(true)
			end
		end)
	end)

	t.describe("Lobby camera (CameraConfig, LobbyWalk)", function()
		t.it("keeps the lobby in third person with its boom key (0 studs)", function()
			local key = LobbyWalk.Tuning.CameraKey
			t.expect(table.find(CameraConfig.FirstPerson.ThirdPersonBoomKeys, key)).never.toBeNil()
			t.expect(FirstPerson.wanted(FirstPerson.View.First, "Kid", false, {})).toBe(true)
			t.expect(FirstPerson.wanted(FirstPerson.View.First, "Kid", false, { [key] = 0 })).toBe(false)
		end)

		t.it("lets the camera through the plate's invisible wall (the wall folder gets the pass tag)", function()
			t.expect(type(CameraConfig.Collision.PassTag)).toBe("string")
			t.expect(#CameraConfig.Collision.PassTag > 0).toBe(true)
			t.expect(LobbyWalk.Tuning.WallsName).toBe(PlateBuilder.Folders.Walls)
		end)

		t.it("uses Roblox's camera unless the CameraStyle attribute says Match or Orbit (2026-11-03; the rollbacks)", function()
			t.expect(LobbyWalk.Tuning.DefaultStyle).toBe("Roblox")
			t.expect(LobbyWalk.styleOf(nil)).toBe("Roblox")
			t.expect(LobbyWalk.styleOf("Roblox")).toBe("Roblox")
			t.expect(LobbyWalk.styleOf("orbit")).toBe("Roblox")
			t.expect(LobbyWalk.styleOf(1)).toBe("Roblox")
			t.expect(LobbyWalk.styleOf("Match")).toBe("Match")
			t.expect(LobbyWalk.styleOf("Orbit")).toBe("Orbit")
		end)

		t.it("shows the follow rig's own resting frame behind the spawn pad before the walker is there", function()
			local origin = LobbyPlateConfig.Origin
			local world = FakeWorld.new({ FakeWorld.box(origin - Vector3.new(0, 2, 0), Vector3.new(400, 4, 400)) })
			local cast = FakeWorld.caster(world)
			for _, yaw in { LobbyPlateConfig.SpawnFacing, 1.2, -2.5 } do
				local rig = FollowRig.new()
				local input: FollowRig.FollowInput = {
					Feet = origin,
					Anchor = origin + Vector3.new(0, 3, 0),
					Velocity = Vector3.zero,
					Grounded = true,
					Profile = "Kid",
					Flight = false,
					Yaw = yaw,
					Pitch = math.rad(CameraConfig.Pitch.Initial),
					RecoilKick = 0,
					BoomDelta = 0,
				}
				local output = rig:Step(DT, input, cast)
				for _ = 2, 90 do
					output = rig:Step(DT, input, cast)
				end
				local pose = LobbyWalk.padPose(origin, yaw)
				t.expect(pose.Position).toBeCloseTo(output.CFrame.Position, 1e-3)
				t.expect(pose.LookVector).toBeCloseTo(output.CFrame.LookVector, 1e-5)
				t.expect(pose.UpVector).toBeCloseTo(output.CFrame.UpVector, 1e-5)
			end
		end)
	end)

	t.describe("Roblox camera (2026-11-03, LobbyWalk / WalkTouch)", function()
		local DROP = LobbyPlateConfig.Walker.RootSize.Y / 2 + LobbyPlateConfig.Walker.HipHeight

		t.it("follows Roblox's own subject rule and puts the focus on the kid's head", function()
			local R15, R6 = Enum.HumanoidRigType.R15, Enum.HumanoidRigType.R6
			t.expect(LobbyWalk.stockFocusLift(R15, true, 2)).toBeCloseTo(1.5, 1e-9)
			t.expect(LobbyWalk.stockFocusLift(R15, true, 3)).toBeCloseTo(2, 1e-9) -- the root's extra half height
			t.expect(LobbyWalk.stockFocusLift(R15, false, 2)).toBeCloseTo(2, 1e-9)
			t.expect(LobbyWalk.stockFocusLift(R6, true, 2)).toBeCloseTo(1.5, 1e-9)
			for _, auto in { true, false } do
				local lift = LobbyWalk.stockFocusLift(R15, auto, LobbyPlateConfig.Walker.RootSize.Y)
				local offset = LobbyWalk.robloxOffset(lift, DROP, LobbyWalk.Tuning.RobloxFocusHeight)
				t.expect(offset.X).toBe(0)
				t.expect(offset.Z).toBe(0)
				-- feet + drop = the root centre; + lift + offset = the focus
				t.expect(DROP + lift + offset.Y).toBeCloseTo(LobbyWalk.Tuning.RobloxFocusHeight, 1e-5) -- Vector3 is float32
			end
			-- the kid's head centre is ~3.33 above the feet (settings-live, 2026-10-10)
			t.expect(math.abs(LobbyWalk.Tuning.RobloxFocusHeight - 3.33) < 0.25).toBe(true)
			t.expect(LobbyWalk.Tuning.RobloxFov).toBe(70) -- Roblox's default FieldOfView
		end)

		t.it("starts a new walker's view behind it, at the given zoom, looking down along its facing", function()
			local feet = LobbyPlateConfig.Origin + Vector3.new(3, 0, -4)
			for _, yaw in { LobbyPlateConfig.SpawnFacing, 1.1, -2.7 } do
				local pose = LobbyWalk.robloxPose(feet, yaw, 12.5, LobbyWalk.Tuning.RobloxStartPitch)
				local focus = feet + Vector3.yAxis * LobbyWalk.Tuning.RobloxFocusHeight
				t.expect((pose.Position - focus).Magnitude).toBeCloseTo(12.5, 1e-4)
				t.expect(pose.LookVector).toBeCloseTo((focus - pose.Position).Unit, 1e-5) -- looks at the focus
				t.expect(WalkCamera.yawOf(pose.LookVector, 0)).toBeCloseTo(yaw, 1e-5) -- along the walker's facing
				t.expect(pose.LookVector.Y < 0).toBe(true) -- looking down
				t.expect(math.asin(pose.LookVector.Y)).toBeCloseTo(LobbyWalk.Tuning.RobloxStartPitch, 1e-5)
				t.expect(pose.UpVector.Y > 0).toBe(true) -- no roll / upside down
			end
		end)

		t.it("keeps the zoom out of Roblox's first-person snap (the free mouse) unless an attribute asks for it", function()
			local low, high = LobbyWalk.zoomRange(nil, nil, 128)
			t.expect(low).toBe(LobbyWalk.Tuning.RobloxMinZoom)
			t.expect(low > 1).toBe(true) -- Roblox snaps into first person (mouse locked) under 1 stud
			t.expect(high).toBe(128) -- the player's own (StarterPlayer) maximum
			low, high = LobbyWalk.zoomRange(0.5, 40, 128)
			t.expect(low).toBe(0.5)
			t.expect(high).toBe(40)
			low, high = LobbyWalk.zoomRange(-3, 2, 128) -- never under Roblox's 0.5, never max < min
			t.expect(low).toBe(0.5)
			t.expect(high).toBe(2)
			low, high = LobbyWalk.zoomRange(10, 6, 128)
			t.expect(low).toBe(10)
			t.expect(high).toBe(10)
			low, high = LobbyWalk.zoomRange("near", 0 / 0, 64) -- not numbers: the defaults
			t.expect(low).toBe(LobbyWalk.Tuning.RobloxMinZoom)
			t.expect(high).toBe(64)
			t.expect(LobbyWalk.Tuning.RobloxStartDistance).toBe(12.5) -- Roblox's default zoom
		end)

		t.it("gives the touch stick a sinking zone (Active, the stick's area) only while asked", function()
			local holder = Instance.new("Folder")
			local touch = WalkTouch.new(holder)
			local gui = holder:FindFirstChild(WalkTouch.Tuning.GuiName) :: ScreenGui
			t.expect(gui).never.toBeNil()
			local zone = gui:FindFirstChild("StickZone") :: Frame
			t.expect(zone).never.toBeNil()
			t.expect(zone.Active).toBe(true)
			t.expect(zone.BackgroundTransparency).toBe(1)
			t.expect(zone.Position).toBe(UDim2.fromScale(0, WalkTouch.Tuning.StickZoneY))
			t.expect(zone.Size).toBe(UDim2.fromScale(WalkTouch.Tuning.StickZoneX, 1 - WalkTouch.Tuning.StickZoneY))
			t.expect(zone.Visible).toBe(false)
			t.expect(zone.ZIndex < (gui:FindFirstChild("Jump") :: GuiObject).ZIndex).toBe(true) -- under JUMP
			touch:SetCameraSink(true)
			local UserInputService = game:GetService("UserInputService")
			local touchLast = UserInputService:GetLastInputType() == Enum.UserInputType.Touch
			t.expect(zone.Visible).toBe(touchLast or not UserInputService.MouseEnabled)
			touch:SetCameraSink(false)
			t.expect(zone.Visible).toBe(false)
			touch:Destroy()
			holder:Destroy()
		end)
	end)

	t.describe("Unarmed walkers (KidPoser, PuppetAnimator)", function()
		local B = KidRig.BoneIndex

		local function posed(unarmed: boolean, speed: number, phase: number): RigSolver.Pose
			local params = KidPoser.newParams()
			params.Speed = speed
			params.GaitPhase = phase
			params.Time = 0.3
			params.Unarmed = unarmed
			local pose = RigSolver.newPose(KidRig.BoneCount)
			KidPoser.solve(params, pose)
			return pose
		end

		t.it("standing: both arms hang alike instead of the gun carry", function()
			local armed, unarmed = posed(false, 0, 0), posed(true, 0, 0)
			t.expect(math.abs(armed.P[B.ShoulderR] - armed.P[B.ShoulderL]) > 0.2).toBe(true) -- the carry
			t.expect(unarmed.P[B.ShoulderR]).toBeCloseTo(unarmed.P[B.ShoulderL], 1e-6)
			t.expect(unarmed.P[B.ElbowR]).toBeCloseTo(unarmed.P[B.ElbowL], 1e-6)
			t.expect(unarmed.R[B.ShoulderR]).toBeCloseTo(-unarmed.R[B.ShoulderL], 1e-6)
		end)

		t.it("running: the arms swing opposite each other with matching elbows, and nothing reaches for a gun", function()
			local params = KidPoser.newParams()
			params.Speed = 30
			params.Unarmed = true
			for _, phase in { 0.1, 0.35, 0.6, 0.85 } do
				local pose = posed(true, 30, phase)
				t.expect(pose.P[B.ElbowR]).toBeCloseTo(pose.P[B.ElbowL], 1e-6)
				local swingL, swingR = pose.P[B.ShoulderL], pose.P[B.ShoulderR]
				t.expect(swingL * swingR <= 1e-6).toBe(true) -- opposite (or one at rest)
			end
			t.expect(KidPoser.carryWeight(params)).toBe(0)
			t.expect(KidPoser.supportWeight(params)).toBe(0)
			params.Unarmed = nil
			t.expect(KidPoser.carryWeight(params) > 0).toBe(true) -- armed: unchanged
		end)

		t.it("a pooled puppet is armed again for its next owner (Reset clears Unarmed)", function()
			local animator = PuppetAnimator.new()
			animator.Kid.Unarmed = true
			animator:Reset(CharacterState.Id.KidGround)
			t.expect(animator.Kid.Unarmed).toBeNil()
		end)
	end)
end
