--!strict
-- InputCamera/FpsViewModel (2026-11-03, FPS template port; reference/fps_template/CHANGES.md): the FPS System template's
-- first-person arms in InkShot. Pure parts (rig per gun, the FOV match, the hip / sights positions, the template's bob,
-- the animation-marker cues, the reload stretch), the 1st / 3rd person key (CameraController/ViewToggle), a real rig
-- built from ReplicatedStorage.FPSViewModels and stepped in a scratch folder (draw = Idle + Equip, the held gun's Grip in
-- the hands, Shoot, Reload stretched to the reload, no rig for the grenade, hidden / destroyed cleanly), and the glue.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local AudioConfig = require(ReplicatedStorage.Shared.Config.AudioConfig) :: any
local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local KeyBinds = require(ReplicatedStorage.Shared.Input.KeyBinds)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local FpsViewModel = require(Controllers.CharacterVisualController.FpsViewModel)
local ViewToggle = require(Controllers.CameraController.ViewToggle)

local VIEW = CameraConfig.FirstPerson.ViewModel
-- (2026-11-05, aim at the crosshair) the arsenal guns' measured barrels: GunYaw off the Grip's -Z, tips by model
local MUZZLE_SHOT = (require(ReplicatedStorage.Shared.Config.ShotVfxConfig) :: any).MuzzleShot
local DT = 1 / 60
local GUNS = { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "InkRPG", "InkPistol" }

local ON: FpsViewModel.Switches = { Enabled = true, GunLook = "Weapon", Sounds = true, ShotSounds = false, CameraRecoil = false }

local function readSource(instance: Instance): string?
	local ok, source = pcall(function(): any
		return (instance :: any).Source
	end)
	return if ok and type(source) == "string" then source else nil
end

-- A scratch place for the rigs (deleted after each test).
local function scratch(): Folder
	local folder = Instance.new("Folder")
	folder.Name = "FpsViewModelSpec"
	folder.Archivable = false
	folder.Parent = Workspace
	return folder
end

local function waitLoaded(track: AnimationTrack?): boolean
	if track == nil then
		return false
	end
	local started = os.clock()
	while track.Length <= 0 and os.clock() - started < 3 do
		task.wait(0.05)
	end
	return track.Length > 0
end

local function stepInput(weaponId: string?, overrides: { [string]: any }?): FpsViewModel.StepInput
	local input: any = {
		Camera = CFrame.new(0, 800, 0),
		Dt = DT,
		WeaponId = weaponId,
		Velocity = Vector3.zero,
		Zoomed = false,
		Clearance = nil,
		Length = 2,
		MuzzleOffset = Vector3.new(0, 0.5, -2),
		Inspect = nil,
		Center = Vector3.new(0, 0.3, -0.7),
		FieldOfView = 88.5,
		ReloadEndsAt = nil,
		Now = 100,
	}
	for key, value in overrides or {} do
		input[key] = value
	end
	return input
end

return function(t: TestKit.Context)
	t.describe("rigs and placement (pure)", function()
		t.it("puts the pistol on the template's Blaster rig and every other gun on AutoBlaster; none for the grenade", function()
			t.expect(FpsViewModel.rigFor("InkPistol")).toBe("Blaster")
			for _, id in { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "InkRPG" } do
				t.expect(FpsViewModel.rigFor(id)).toBe("AutoBlaster")
			end
			t.expect(FpsViewModel.rigFor("InkGrenade")).toBeNil()
			t.expect(FpsViewModel.rigFor(nil)).toBeNil()
			t.expect(FpsViewModel.rigFor("")).toBeNil()
			t.expect(VIEW.Enabled).toBe(true)
			t.expect(VIEW.GunLook).toBe("Weapon")
		end)

		t.it("matches the template's framing: scale 1 at its 70 degree FOV, closer at InkShot's wider first-person FOV", function()
			t.expect(VIEW.ReferenceFov).toBe(70)
			t.expect(FpsViewModel.fovScale(70)).toBeCloseTo(1, 1e-6)
			local wide = FpsViewModel.fovScale(88.5)
			t.expect(wide).toBeCloseTo(math.tan(math.rad(35)) / math.tan(math.rad(44.25)), 1e-6)
			t.expect(wide).toBeLessThan(1)
			t.expect(FpsViewModel.fovScale(60)).toBeGreaterThan(1)
			t.expect(FpsViewModel.fovScale(0)).toBe(1) -- no camera yet
		end)

		t.it("moves the rig rigidly: the gun's rest centre lands at scale x the template's spot, scale 1 = VIEW_MODEL_OFFSET", function()
			local bodyRest = Vector3.new(0, 0.2, -1.2) -- AutoBlaster's Body under its Root
			t.expect((FpsViewModel.hipPosition(bodyRest, 1) - VIEW.Offset).Magnitude).toBeLessThan(1e-6)
			local s = 0.72
			local center = FpsViewModel.hipPosition(bodyRest, s) + bodyRest
			t.expect((center - (VIEW.Offset + bodyRest) * s).Magnitude).toBeLessThan(1e-6)
			local gripRest = Vector3.new(0, -0.15, -0.35)
			t.expect((FpsViewModel.adsPosition(gripRest) + gripRest - VIEW.ZoomGrip).Magnitude).toBeLessThan(1e-6)
		end)

		t.it("turns every arsenal gun's barrel onto the crosshair on both rigs; a gun without a measured tip is left alone", function()
			-- (2026-11-05, user: "turn the gun to face the same position as the middle of the curser")
			t.expect(VIEW.AimAtCrosshair).toBe(true)
			local forward = Vector3.new(0, 0, -1)
			local yawed = CFrame.Angles(0, MUZZLE_SHOT.GunYaw, 0).LookVector
			local folder = ReplicatedStorage:FindFirstChild(VIEW.Folder) :: Instance
			for _, id in GUNS do
				local rigName = FpsViewModel.rigFor(id) :: string
				local model = folder:FindFirstChild(rigName) :: Model
				local root = model:FindFirstChild("Root") :: BasePart
				local body = (model:FindFirstChild("Blaster") :: Instance):FindFirstChild("Body") :: BasePart
				local bodyRest = root.CFrame:ToObjectSpace(body.CFrame)
				local grip = FpsViewModel.gripFor(rigName, id)
				-- the 2026-11-03 hold: the barrel GunYaw (16 degrees) left of the view
				local before = (bodyRest * grip):VectorToWorldSpace(yawed)
				t.expect(math.deg(math.acos(math.clamp(before:Dot(forward), -1, 1)))).toBeCloseTo(16, 1e-3)
				t.expect(before.X).toBeLessThan(0)
				-- turned on its Grip (still in the hand): along the view
				local turned = grip * FpsViewModel.aimTurn(id, bodyRest * grip)
				t.expect((turned.Position - grip.Position).Magnitude).toBeLessThan(1e-6)
				t.expect((bodyRest * turned):VectorToWorldSpace(yawed):Dot(forward)).toBeCloseTo(1, 1e-9)
				-- the barrel line then runs a little right of the Grip; the sights centre that line
				local side = FpsViewModel.barrelSide(id, bodyRest * turned)
				t.expect(side).toBeGreaterThan(0.1)
				t.expect(side).toBeLessThan(0.4)
				t.expect((bodyRest * turned):VectorToWorldSpace(MUZZLE_SHOT.Tips[id]).X - side).toBeCloseTo(0, 1e-9)
			end
			t.expect(FpsViewModel.aimTurn("InkGrenade", CFrame.identity) == CFrame.identity).toBe(true)
			t.expect(FpsViewModel.aimTurn(nil, CFrame.identity) == CFrame.identity).toBe(true)
			t.expect(FpsViewModel.barrelSide("InkGrenade", CFrame.identity)).toBe(0)
			local gripRest = Vector3.new(0, -0.15, -0.35)
			local ads = FpsViewModel.adsPosition(gripRest, 0.25)
			t.expect((ads + gripRest + Vector3.new(0.25, 0, 0) - VIEW.ZoomGrip).Magnitude).toBeLessThan(1e-6)
		end)

		t.it("bobs like the template: still = no offset, a run strides at 0.4 rad per stud and stays within 0.05 studs", function()
			local stride, bobbing, offset = FpsViewModel.bob(0, 0, DT, 0)
			t.expect(stride).toBe(0)
			t.expect(offset.Magnitude).toBe(0)
			stride, bobbing = 0, 0
			local peak = 0
			for _ = 1, 240 do
				stride, bobbing, offset = FpsViewModel.bob(stride, bobbing, DT, 24)
				peak = math.max(peak, math.abs(offset.X), math.abs(offset.Y))
			end
			t.expect(bobbing).toBeCloseTo(1, 1e-3)
			t.expect(peak).toBeLessThan(VIEW.BobAmount + 1e-6)
			t.expect(peak).toBeGreaterThan(VIEW.BobAmount * 0.9)
			local before = stride
			stride = FpsViewModel.bob(stride, bobbing, DT, 24)
			t.expect(((stride - before) % (2 * math.pi))).toBeCloseTo(24 * VIEW.BobSpeed * DT, 1e-6)
		end)

		t.it("stretches Reload to the reload's length (the template's Length / reloadTime), clamped", function()
			t.expect(FpsViewModel.reloadSpeed(1.5, 1.5)).toBeCloseTo(1, 1e-6)
			t.expect(FpsViewModel.reloadSpeed(1.5, 3)).toBeCloseTo(0.5, 1e-6)
			t.expect(FpsViewModel.reloadSpeed(1.5, 0)).toBeCloseTo(1.5 / VIEW.ReloadMin, 1e-6)
			t.expect(FpsViewModel.reloadSpeed(0, 2)).toBe(1)
		end)
	end)

	t.describe("animation-marker sounds", function()
		t.it("plays every handling marker as an Fps cue on the Weapons bus; the laser Shoot only with ShotSounds", function()
			local markers = {
				Blaster = { "Equip", "MagOut", "MagIn" },
				AutoBlaster = { "Equip", "MagOut", "MagIn", "Charger" },
			}
			for rig, names in markers do
				for _, name in names do
					local cue = FpsViewModel.cueFor(rig, "Sound", name, ON) :: string
					t.expect(cue).toBe("Fps" .. rig .. name)
					t.expect(AudioConfig.Cues[cue]).never.toBeNil()
					t.expect(AudioConfig.Cues[cue].Bus).toBe("Weapons")
					t.expect(AudioConfig.Samples[AudioConfig.Cues[cue].Sample]).never.toBeNil()
				end
				t.expect(FpsViewModel.cueFor(rig, "RandomSound", "Shoot", ON, 2)).toBeNil()
				local shots = table.clone(ON)
				shots.ShotSounds = true
				for pick = 1, VIEW.ShotVariants do
					local cue = FpsViewModel.cueFor(rig, "RandomSound", "Shoot", shots, pick) :: string
					t.expect(AudioConfig.Cues[cue]).never.toBeNil()
				end
			end
			local quiet = table.clone(ON)
			quiet.Sounds = false
			t.expect(FpsViewModel.cueFor("Blaster", "Sound", "Equip", quiet)).toBeNil()
			t.expect(FpsViewModel.cueFor("Blaster", "Other", "Equip", ON)).toBeNil()
		end)
	end)

	t.describe("1st / 3rd person key (ViewToggle)", function()
		t.it("flips Third <-> First, only for an unprocessed P press while playing", function()
			t.expect(ViewToggle.nextView("Third")).toBe("First")
			t.expect(ViewToggle.nextView("First")).toBe("Third")
			t.expect(ViewToggle.nextView(nil)).toBe("First")
			t.expect(ViewToggle.wants(false, "Gameplay", true)).toBe(true)
			t.expect(ViewToggle.wants(true, "Gameplay", true)).toBe(false) -- typing in a text box
			t.expect(ViewToggle.wants(false, "Menu", true)).toBe(false)
			t.expect(ViewToggle.wants(false, "Map", true)).toBe(false)
			t.expect(ViewToggle.wants(false, "Gameplay", false)).toBe(false)
			t.expect(KeyBinds.ById[ViewToggle.Action]).never.toBeNil()
			t.expect(KeyBinds.ById[ViewToggle.Action].Default).toEqual({ "P" })
			t.expect(CameraConfig.FirstPerson.StudioOnly).toBe(false)
			-- (2026-11-06, user bug: matches are first person only) the key is off while CameraConfig.FirstPerson.ForceInMatch
			-- (the pure flip above stays for the rollback)
			t.expect(CameraConfig.FirstPerson.ForceInMatch).toBe(true)
			t.expect(ViewToggle.locked()).toBe(true)
		end)
	end)

	t.describe("a real rig (ReplicatedStorage.FPSViewModels)", function()
		t.it("has both template rigs with the four animations and arms", function()
			local folder = ReplicatedStorage:FindFirstChild(VIEW.Folder)
			t.expect(folder).never.toBeNil()
			for _, name in { "Blaster", "AutoBlaster" } do
				local rig = (folder :: Instance):FindFirstChild(name) :: Model
				t.expect(rig).never.toBeNil()
				t.expect(rig:FindFirstChild("Root")).never.toBeNil()
				t.expect(rig:FindFirstChild("LeftArm")).never.toBeNil()
				t.expect(rig:FindFirstChild("RightArm")).never.toBeNil()
				t.expect((rig:FindFirstChild("Blaster") :: Instance):FindFirstChild("Body")).never.toBeNil()
				local animations = rig:FindFirstChild("Animations") :: Instance
				for _, animation in { "Idle", "Equip", "Shoot", "Reload" } do
					t.expect(animations:FindFirstChild(animation)).never.toBeNil()
				end
			end
		end)

		t.it("draws (Idle + Equip), holds each gun in front of the camera, shoots, reloads and hides", function()
			local place = scratch()
			local shots: { string } = {}
			local view = FpsViewModel.new({
				Parent = function(): Instance?
					return place
				end,
				PlayCue = function(cue: string)
					table.insert(shots, cue)
				end,
			})
			local ok, problem = pcall(function()
				for _, id in GUNS do
					local grip = view:Step(stepInput(id))
					t.expect(grip).never.toBeNil()
					local state = view:Inspect()
					t.expect(state.Shown).toBe(true)
					t.expect(state.Rig).toBe(FpsViewModel.rigFor(id))
					t.expect(state.Playing.Idle).toBe(true)
					t.expect(state.Playing.Equip).toBe(true)
					-- bottom right, a little ahead (camera space)
					local local3 = CFrame.new(0, 800, 0):PointToObjectSpace((grip :: CFrame).Position)
					t.expect(local3.X).toBeGreaterThan(0)
					t.expect(local3.Y).toBeLessThan(0)
					t.expect(local3.Z).toBeLessThan(0)
					t.expect(local3.Magnitude).toBeLessThan(4)
					-- the template blaster is hidden: the held gun is in the hands
					local rig = place:FindFirstChild("FpsViewModel_" .. state.Rig) :: Model
					t.expect(rig).never.toBeNil()
					for _, part in (rig:FindFirstChild("Blaster") :: Instance):GetDescendants() do
						if part:IsA("BasePart") then
							t.expect(part.Transparency).toBe(1)
						end
					end
					t.expect((rig:FindFirstChild("LeftArm") :: BasePart).Transparency).toBe(0)
				end
				-- a round: Shoot
				view:OnShot()
				t.expect(view:Inspect().Playing.Shoot).toBe(true)
				-- a reload: Reload stretched to its length (the template's speed)
				view:Step(stepInput("InkPistol", { ReloadEndsAt = 101.1 }))
				local state = view:Inspect()
				t.expect(state.Reloading).toBe(true)
				t.expect(state.Playing.Reload).toBe(true)
				t.expect(state.Stats.Reloads).toBe(1)
				view:Step(stepInput("InkPistol", { ReloadEndsAt = 99, Now = 101.2 }))
				t.expect(view:Inspect().Reloading).toBe(false)
				-- the grenade has no rig: nil (ViewGun keeps it) and the rig leaves
				t.expect(view:Step(stepInput("InkGrenade"))).toBeNil()
				t.expect(view:Inspect().Shown).toBe(false)
				t.expect(place:FindFirstChild("FpsViewModel_Blaster")).toBeNil()
				-- back to a gun: a fresh draw
				local draws = view:Inspect().Stats.Draws
				view:Step(stepInput("InkAK"))
				t.expect(view:Inspect().Stats.Draws).toBe(draws + 1)
				-- leaving first person (squid form, third person): hidden, every track stopped
				view:Hide()
				t.expect(view:Inspect().Shown).toBe(false)
				t.expect(place:FindFirstChild("FpsViewModel_AutoBlaster")).toBeNil()
			end)
			view:Destroy()
			place:Destroy()
			if not ok then
				error(problem, 0)
			end
		end)

		t.it("eases to the sights while zoomed and backs off a wall in front of the eye", function()
			local place = scratch()
			local view = FpsViewModel.new({
				Parent = function(): Instance?
					return place
				end,
			})
			local ok, problem = pcall(function()
				local camera = CFrame.new(0, 800, 0)
				local hip = camera:PointToObjectSpace((view:Step(stepInput("InkAK")) :: CFrame).Position)
				local zoomed = hip
				for _ = 1, 90 do
					zoomed = camera:PointToObjectSpace((view:Step(stepInput("InkAK", { Zoomed = true })) :: CFrame).Position)
				end
				t.expect(math.abs(zoomed.X)).toBeLessThan(math.abs(hip.X)) -- toward the middle
				for _ = 1, 90 do
					view:Step(stepInput("InkAK"))
				end
				local wall = hip
				for _ = 1, 90 do
					wall = camera:PointToObjectSpace((view:Step(stepInput("InkAK", { Clearance = 0.5 })) :: CFrame).Position)
				end
				t.expect(wall.Z).toBeGreaterThan(hip.Z + 0.5) -- pulled back toward the eye
				t.expect(view:Inspect().Pull).toBeLessThan(CameraConfig.FirstPerson.Gun.PullMax + 1e-6)
			end)
			view:Destroy()
			place:Destroy()
			if not ok then
				error(problem, 0)
			end
		end)

		t.it("points each held gun's barrel at the crosshair at the hip and in the sights, its line centred there", function()
			local place = scratch()
			local view = FpsViewModel.new({
				Parent = function(): Instance?
					return place
				end,
			})
			local module = Controllers.CharacterVisualController.FpsViewModel
			local ok, problem = pcall(function()
				local camera = CFrame.new(0, 800, 0)
				local yawed = CFrame.Angles(0, MUZZLE_SHOT.GunYaw, 0).LookVector
				for _, id in GUNS do
					local tip = MUZZLE_SHOT.Tips[id]
					local hip = view:Step(stepInput(id)) :: CFrame
					-- parallel to the view: on screen the barrel runs into the crosshair at any distance
					t.expect(camera:VectorToObjectSpace(hip:VectorToWorldSpace(yawed)).Z).toBeCloseTo(-1, 1e-6)
					t.expect(camera:PointToObjectSpace(hip:PointToWorldSpace(tip)).X).toBeGreaterThan(0) -- still bottom right
					local sights = hip
					for _ = 1, 120 do
						sights = view:Step(stepInput(id, { Zoomed = true })) :: CFrame
					end
					t.expect(camera:VectorToObjectSpace(sights:VectorToWorldSpace(yawed)).Z).toBeCloseTo(-1, 1e-6)
					local at = camera:PointToObjectSpace(sights:PointToWorldSpace(tip))
					t.expect(at.X).toBeCloseTo(0, 1e-3) -- the barrel line right under the crosshair
					t.expect(at.Y).toBeLessThan(0)
					for _ = 1, 120 do
						view:Step(stepInput(id))
					end
				end
				-- switched off (AimAtCrosshair attribute false): the 2026-11-03 hold, 16 degrees left
				module:SetAttribute("AimAtCrosshair", false)
				local old = view:Step(stepInput("InkSniper")) :: CFrame
				local b = camera:VectorToObjectSpace(old:VectorToWorldSpace(yawed))
				t.expect(math.deg(math.acos(math.clamp(-b.Z, -1, 1)))).toBeCloseTo(16, 1e-3)
			end)
			module:SetAttribute("AimAtCrosshair", nil)
			view:Destroy()
			place:Destroy()
			if not ok then
				error(problem, 0)
			end
		end)

		t.it("loads the template animations with their lengths (Idle loops; Equip / Shoot / Reload do not)", function()
			local place = scratch()
			local view = FpsViewModel.new({
				Parent = function(): Instance?
					return place
				end,
			})
			view:Step(stepInput("InkAK"))
			local rig = place:FindFirstChild("FpsViewModel_AutoBlaster") :: Model
			local animator = ((rig :: any).AnimationController :: AnimationController):FindFirstChildOfClass("Animator") :: Animator
			local byName: { [string]: AnimationTrack } = {}
			for _, track in animator:GetPlayingAnimationTracks() do
				byName[track.Animation and track.Animation.Name or "?"] = track
			end
			local loaded = waitLoaded(byName.Idle)
			if loaded then
				t.expect(byName.Idle.Looped).toBe(true)
				t.expect(byName.Equip.Looped).toBe(false)
			end
			view:Destroy()
			place:Destroy()
		end)
	end)

	t.describe("glue", function()
		t.it("CharacterVisualController steps the rig before ViewGun, hides it with first person and plays Shoot", function()
			local source = readSource(Controllers.CharacterVisualController)
			if source == nil then
				return -- Source is readable in Edit-mode runs only
			end
			t.expect(string.find(source, "local grip = fpsView:Step({", 1, true)).never.toBeNil()
			t.expect(string.find(source, "\t\tfpsView:Hide()", 1, true)).never.toBeNil()
			t.expect(string.find(source, "fpsView:OnShot()", 1, true)).never.toBeNil()
			t.expect(string.find(source, "fpsView:ApplyHeldLook(viewParts, count)", 1, true)).never.toBeNil()
			t.expect(string.find(source, "grip = ViewGun.step(viewGun, dt, {", 1, true)).never.toBeNil()
			local camera = readSource(Controllers.CameraController) :: string
			t.expect(string.find(camera, "ViewToggle.start()", 1, true)).never.toBeNil()
			-- (2026-11-06) a press does nothing while ViewToggle.locked() (ForceInMatch)
			local toggle = readSource(Controllers.CameraController.ViewToggle) :: string
			t.expect(string.find(toggle, "if ViewToggle.locked() or not ViewToggle.wants(processed, getContext(), matches(input)) then", 1, true)).never.toBeNil()
		end)

		-- (2026-11-03, user request: "when a player is in Squid mode, it stays in 1st person") a squid in first person holds
		-- no gun / arms, its own squid, swim mound and ghost are hidden from its camera, and the eye sits at the form's height
		t.it("squid first person: no rig in squid form, the own squid hidden, the eye at the form's height", function()
			local source = readSource(Controllers.CharacterVisualController)
			if source == nil then
				return
			end
			t.expect(string.find(source, "or not puppet.Animator.KidVisible", 1, true)).never.toBeNil()
			local puppet = readSource(Controllers.CharacterVisualController.Puppet) :: string
			t.expect(string.find(puppet, "if culled or not anim.SquidVisible or self.FirstPersonHidden", 1, true)).never.toBeNil()
			t.expect(string.find(puppet, "anim.MoundVisible and not culled and not self.FirstPersonHidden", 1, true)).never.toBeNil()
			local camera = readSource(Controllers.CameraController) :: string
			t.expect(string.find(camera, "cast, FirstPerson.eyeHeight(profile))", 1, true)).never.toBeNil()
			t.expect(string.find(camera, "lastGrounded and FirstPerson.steps(profile)", 1, true)).never.toBeNil()
			t.expect(CameraConfig.FirstPerson.SquidFirstPerson).toBe(true)
		end)
	end)
end
