--!strict
--[[
	InputCamera/FpsShowWall (2026-11-12, weapon inspect; the user: "Yes, fix it"; reference/weapon_inspect/build/wall/
	CHANGES.md), Edit mode. Seen live: with a wall about 3 studs in front of the eye the first-person Showcase inspect
	borrowed the HIP's wall pull whole (the hip holds the barrel straight ahead, so its pull is sized for the gun's
	whole length, up to Gun.PullMax) and the sniper's inspect filled the screen. Now the pose backs off by its own
	reach, and by Showcase.WallPullMax at most:
	  * FpsViewModel.showReach / showPull (pure);
	  * the real rig stepped at a long look: open = no pull; a wall the pose does not reach = the hip backs off as
	    before and the inspect stays where it shows; a wall inside its reach = it backs off just enough; nose to the
	    wall = the cap; the wall gone = the open pose again; no step when a wall comes up;
	  * the switch: attribute ShowWallPull = "Hip" on FpsViewModel = the 2026-11-10 behaviour.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local InspectConfig = require(ReplicatedStorage.Shared.Config.InspectConfig)
local InspectShow = require(ReplicatedStorage.Shared.Characters.InspectShow)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local FpsViewModel = require(Controllers.CharacterVisualController.FpsViewModel)

local GUN = CameraConfig.FirstPerson.Gun
local SHOW = InspectConfig.Showcase :: any
local DT = 1 / 60
local EYE = CFrame.new(0, 800, 0)
-- a long gun as the puppet reports it (Grip frame): the muzzle 3.4 studs up the barrel, the box centre, a handguard
-- point
local LENGTH = 3.4
local MUZZLE = Vector3.new(0, 0.25, -3.4)
local CENTER = Vector3.new(0, 0.2, -1.2)
local SUPPORT = Vector3.new(0.2, -0.1, -1.6)

local function scratch(): Folder
	local folder = Instance.new("Folder")
	folder.Name = "FpsShowWallSpec"
	folder.Archivable = false
	folder.Parent = Workspace
	return folder
end

local function stepInput(weaponId: string, overrides: { [string]: any }?): FpsViewModel.StepInput
	local input: any = {
		Camera = EYE,
		Dt = DT,
		WeaponId = weaponId,
		Velocity = Vector3.zero,
		Zoomed = false,
		Clearance = nil,
		Length = LENGTH,
		MuzzleOffset = MUZZLE,
		Inspect = nil,
		Center = CENTER,
		Support = SUPPORT,
		FieldOfView = 80,
		ReloadEndsAt = nil,
		Now = 100,
		Motion = 0, -- the rig's own placement (ViewFeel's breathing and sway ride on top of it in play)
	}
	for key, value in overrides or {} do
		input[key] = value
	end
	return input
end

local function showOf(preset: string, elapsed: number): any
	return { Elapsed = elapsed, Fade = 1, Preset = preset, Sway = 0, SwayT = 0 }
end

local function settle(view: any, weaponId: string, overrides: { [string]: any }?, frames: number): CFrame
	local grip = CFrame.identity
	for _ = 1, frames do
		grip = view:Step(stepInput(weaponId, overrides)) :: CFrame
	end
	return grip
end

-- The gun's box centre in camera space, and how far in front of the eye its deeper end is.
local function centre(grip: CFrame): Vector3
	return EYE:PointToObjectSpace(grip:PointToWorldSpace(CENTER))
end

local function deepest(grip: CFrame): number
	local front = EYE:PointToObjectSpace(grip:PointToWorldSpace(MUZZLE))
	local back = EYE:PointToObjectSpace(grip:PointToWorldSpace(CENTER * 2 - MUZZLE))
	return math.max(-front.Z, -back.Z)
end

local function sourceOf(instance: Instance): string?
	local ok, source = pcall(function(): any
		return (instance :: any).Source
	end)
	return if ok and type(source) == "string" then source else nil -- readable in Edit-mode runs only
end

return function(t: TestKit.Context)
	t.describe("the Showcase inspect and a wall in front of the eye (pure)", function()
		t.it("the numbers: a thin girth, a cap well under the hip's PullMax, the pose's own pull on", function()
			t.expect(SHOW.WallGirth > 0 and SHOW.WallGirth <= 0.4).toBe(true)
			t.expect(SHOW.WallPullMax > 0.2 and SHOW.WallPullMax < GUN.PullMax).toBe(true)
			t.expect(FpsViewModel.showOwnPull()).toBe(true)
		end)

		t.it("showReach: the deeper end of the gun in the pose plus its girth; across the view is far shorter than barrel-first", function()
			local center = Vector3.new(0, 0.1, -0.9)
			local muzzle = Vector3.new(0, 0.1, -3.4)
			local girth = SHOW.WallGirth
			-- barrel-first (the hip's way), the centre 2 studs in front of the eye: the muzzle is 2.5 studs past it
			local ahead = CFrame.new(0, 0, -2) * CFrame.new(-center)
			t.expect(FpsViewModel.showReach(ahead, center, muzzle)).toBeCloseTo(4.5 + girth, 1e-6)
			-- across the view (a side look): both ends at the centre's depth
			local across = CFrame.new(0, 0, -2) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.new(-center)
			t.expect(FpsViewModel.showReach(across, center, muzzle)).toBeCloseTo(2 + girth, 1e-6)
			-- the muzzle toward the eye: the back end (the box centre mirrored) is the deeper one
			local toward = CFrame.new(0, 0, -2) * CFrame.Angles(0, math.pi, 0) * CFrame.new(-center)
			t.expect(FpsViewModel.showReach(toward, center, muzzle)).toBeCloseTo(4.5 + girth, 1e-6)
			-- half way round: 2.5 x cos 60
			local half = CFrame.new(0, 0, -2) * CFrame.Angles(0, math.rad(60), 0) * CFrame.new(-center)
			t.expect(FpsViewModel.showReach(half, center, muzzle)).toBeCloseTo(2 + 1.25 + girth, 1e-6)
		end)

		t.it("showPull: nothing in the open or with room, the shortfall plus WallGap near a wall, never over the cap", function()
			t.expect(FpsViewModel.showPull(2.5, nil)).toBe(0)
			t.expect(FpsViewModel.showPull(2.5, 3)).toBe(0)
			t.expect(FpsViewModel.showPull(2.5, 2.5)).toBeCloseTo(GUN.WallGap, 1e-9)
			t.expect(FpsViewModel.showPull(2.5, 2.3)).toBeCloseTo(0.2 + GUN.WallGap, 1e-9)
			t.expect(FpsViewModel.showPull(2.5, 0.2)).toBeCloseTo(SHOW.WallPullMax, 1e-9)
			t.expect(FpsViewModel.showPull(9, 0)).toBeCloseTo(SHOW.WallPullMax, 1e-9)
		end)
	end)

	t.describe("the Showcase inspect and a wall in front of the eye (the real rig)", function()
		t.it("the hip backs off a wall as before; the inspect backs off only by its own reach, up to the cap, with no step", function()
			local module = Controllers.CharacterVisualController.FpsViewModel
			local place = scratch()
			local view = FpsViewModel.new({
				Parent = function(): Instance?
					return place
				end,
			})
			local ok, problem = pcall(function()
				for _, id in { "InkSniper", "InkAK" } do
					local preset = InspectShow.presetFor(id) or SHOW.DefaultPreset
					local look = { Show = showOf(preset, InspectShow.Presets[preset].Beats.LeftLook) }
					local function looking(clearance: number?): { [string]: any }
						return { Show = look.Show, Clearance = clearance }
					end
					-- the hip, then the inspect in the open: no pull; how deep the gun reaches in the pose
					local hipOpen = centre(settle(view, id, nil, 30))
					local hipReach = deepest(settle(view, id, nil, 1))
					local open = settle(view, id, look, 40)
					t.expect(view:Inspect().Show).toBe(true)
					t.expect(view:Inspect().ShowPull).toBe(0)
					local reach = deepest(open)
					t.expect(reach).toBeLessThan(hipReach - 0.5) -- the pose holds the gun across the view
					-- a wall the pose does not reach: the hip backs off as before ...
					local far = reach + SHOW.WallGirth + GUN.WallGap + 0.3
					settle(view, id, nil, 60)
					local hipWall = centre(settle(view, id, { Clearance = far }, 90))
					local hipPull = view:Inspect().Pull
					t.expect(hipPull).toBeGreaterThan(0.2)
					t.expect(hipWall.Z - hipOpen.Z).toBeCloseTo(hipPull, 1e-3)
					-- ... and the inspect stays where it shows (it used to come that whole pull nearer)
					local wall = settle(view, id, looking(far), 90)
					t.expect(view:Inspect().ShowPull).toBe(0)
					local drift = (centre(wall) - centre(open)).Magnitude
					t.expect(drift).toBeLessThan(0.02)
					-- the switch: the 2026-11-10 behaviour, the hip's pull on the pose
					module:SetAttribute("ShowWallPull", "Hip")
					local old = settle(view, id, looking(far), 3)
					module:SetAttribute("ShowWallPull", nil)
					t.expect(centre(old).Z - centre(open).Z).toBeCloseTo(hipPull, 0.03)
					-- a wall inside the pose's reach: it backs off just enough (its far end a girth and the gap short of it)
					local near = reach - 0.2
					local backed = settle(view, id, looking(near), 120)
					local pull = view:Inspect().ShowPull
					t.expect(pull).toBeCloseTo(0.2 + SHOW.WallGirth + GUN.WallGap, 0.02)
					t.expect(centre(backed).Z - centre(open).Z).toBeCloseTo(pull, 0.02)
					t.expect(deepest(backed)).toBeLessThan(near - GUN.WallGap - SHOW.WallGirth + 0.03)
					-- nose to the wall: the cap, not the hip's whole pull
					local hugging = settle(view, id, looking(1.5), 120)
					t.expect(view:Inspect().ShowPull).toBeCloseTo(SHOW.WallPullMax, 1e-3)
					t.expect(centre(hugging).Z - centre(open).Z).toBeCloseTo(SHOW.WallPullMax, 0.02)
					t.expect(view:Inspect().Pull).toBeGreaterThan(SHOW.WallPullMax) -- the hip's own is still the bigger one
					-- the wall gone: the open pose again
					local again = settle(view, id, look, 120)
					t.expect((centre(again) - centre(open)).Magnitude).toBeLessThan(0.02)
					-- a wall coming up mid-look: eased at the hip's own rate, not a step
					local first = settle(view, id, looking(1.5), 1)
					local step = centre(first).Z - centre(again).Z
					t.expect(step > 0 and step < SHOW.WallPullMax * 0.5).toBe(true)
					print(string.format("[FpsShowWall] %s: the pose reaches %.2f studs (the hip %.2f); a wall at %.2f pulls the hip %.2f and the pose 0 (drift %.4f); at %.2f the pose backs off %.2f; nose to the wall %.2f (the hip %.2f)", id, reach, hipReach, far, hipPull, drift, near, pull, SHOW.WallPullMax, GUN.PullMax))
					settle(view, id, nil, 90) -- the hip again, in the open, before the next gun
				end
			end)
			module:SetAttribute("ShowWallPull", nil)
			view:Destroy()
			place:Destroy()
			if not ok then
				error(problem, 0)
			end
		end)

		t.it("the wiring: the pose adds its own pull, eased like the hip's; the hip's stays where it was", function()
			local source = sourceOf(Controllers.CharacterVisualController.FpsViewModel)
			if source == nil then
				return -- Source is readable in Edit-mode runs only
			end
			for _, needle in {
				"self._showPull = MathUtil.damp(self._showPull, FpsViewModel.showPull(reach, input.Clearance), GUN.PullRate, dt)",
				"spot += Vector3.new(0, 0, (if FpsViewModel.showOwnPull() then self._showPull else self._pull) * engage)",
				"self._pull = MathUtil.damp(self._pull, wantPull, GUN.PullRate, dt)",
				"position += Vector3.new(0, 0, self._pull)",
			} do
				t.expect(string.find(source, needle, 1, true)).never.toBeNil()
			end
		end)
	end)
end
