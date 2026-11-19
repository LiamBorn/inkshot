local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
_G.FPP = _G.FPP or {}
local key = "ViewFeel.spec"
if 2 == 0 then _G.FPP[key] = {} end
local parts = _G.FPP[key]
if parts == nil or #parts ~= 2 then return "ViewFeel.spec: piece 2 out of order (have " .. tostring(parts and #parts) .. ")" end
local piece = [==[		end)

		t.it("rapid fire cannot fold the gun into the eye: clamped at MaxBack / MaxRise", function()
			if not ViewFeel.part("Fire") then
				return
			end
			local state = ViewFeel.new()
			local still = input()
			local kick = Recoil.shot(Recoil.get("InkRPG") :: any, nil)
			steps(state, still, 2, function(_, index)
				if index % 3 == 0 then
					ViewFeel.shot(state, kick)
				end
				t.expect(state.KickMove.Z).toBeLessThanOrEqual(FEEL.Fire.MaxBack + 1e-6)
				t.expect(state.KickTurn.X).toBeLessThanOrEqual(math.rad(FEEL.Fire.MaxRise) + 1e-6)
			end)
		end)

		t.it("impulse() gives the velocity whose swing peaks at the asked size, with or without a bounce", function()
			for _, zeta in { 1, 0.85, 0.6 } do
				local x, v, peak = 0, ViewFeel.impulse(1, 20, zeta), 0
				for _ = 1, 2000 do
					x, v = Spring.stepDamped(x, v, 0, 20, zeta, 1 / 2000)
					peak = math.max(peak, x)
				end
				t.expect(peak).toBeCloseTo(1, 0.04)
			end
		end)
	end)

	t.describe("turning, landing, drawing", function()
		t.it("the gun trails a turn by at most Sway.Max degrees and catches up; a cut is not a turn", function()
			if not ViewFeel.part("Sway") then
				return
			end
			local state = ViewFeel.new()
			local with = input()
			local yaw = 0
			ViewFeel.step(state, with)
			for _ = 1, 30 do -- 180 degrees a second to the left
				yaw += math.rad(180) / 60
				with.Camera = CFrame.new(0, 10, 0) * CFrame.Angles(0, yaw, 0)
				ViewFeel.step(state, with)
			end
			t.expect(math.deg(state.LagYaw)).toBeCloseTo(-FEEL.Sway.Max, 0.01) -- behind = pointing right of the view
			t.expect(state.Out.Turn:VectorToWorldSpace(Vector3.new(0, 0, -2)).X).toBeGreaterThan(0.05)
			t.expect(state.Out.Offset.X).toBeGreaterThan(0.01) -- and slid toward that side
			steps(state, with, 0.45)
			t.expect(math.abs(math.deg(state.LagYaw))).toBeLessThan(0.1)
			-- a respawn / teleport cut: the view jumps round in one frame
			with.Camera = CFrame.new(50, 10, 0) * CFrame.Angles(0, yaw + 2.5, 0)
			ViewFeel.step(state, with)
			t.expect(math.abs(math.deg(state.LagYaw))).toBeLessThan(0.1)
		end)

		t.it("a hard landing dips the gun and it settles; an ordinary step down does nothing", function()
			if not ViewFeel.part("Inertia") then
				return
			end
			local state = ViewFeel.new()
			steps(state, input({ Grounded = false, Velocity = Vector3.new(0, -45, 0) }), 0.3)
			local low = 0
			steps(state, input(), 0.3, function(out)
				low = math.min(low, out.Offset.Y)
			end)
			t.expect(low).toBeLessThan(-0.02)
			t.expect(low).toBeGreaterThan(-0.3)
			steps(state, input(), 2)
			t.expect(state.Out.Offset.Magnitude).toBeLessThan(0.02)
			local soft = ViewFeel.new()
			steps(soft, input({ Grounded = false, Velocity = Vector3.new(0, -12, 0) }), 0.2)
			ViewFeel.step(soft, input())
			t.expect(soft.LagV.Y).toBeGreaterThan(-0.2) -- under LandFrom: no kick (only the lag behind the fall settling)
		end)

		t.it("the quick draw brings the gun up from below in about a fifth of a second; a real draw does not use it", function()
			if not ViewFeel.part("Draw") then
				return
			end
			local state = ViewFeel.new()
			ViewFeel.draw(state, true)
			local first = ViewFeel.step(state, input())
			t.expect(first.Offset.Y).toBeLessThan(FEEL.Draw.Offset.Y * 0.8)
			t.expect(first.Turn:VectorToWorldSpace(Vector3.new(0, 0, -2)).Y).toBeLessThan(-0.5) -- muzzle down
			local last = first.Offset.Y
			steps(state, input(), 0.35, function(out)
				t.expect(out.Offset.Y).toBeGreaterThanOrEqual(last - 0.01) -- it only comes up
				last = out.Offset.Y
			end)
			t.expect(state.Out.Offset.Magnitude).toBeLessThan(0.03)
			local real = ViewFeel.new()
			ViewFeel.draw(real, false)
			t.expect(ViewFeel.step(real, input()).Offset.Magnitude).toBeLessThan(0.02)
		end)

		t.it("the VIEW MOTION factor scales the stride; the sights keep a small share of it", function()
			if not ViewFeel.part("Run") then
				return
			end
			local function swing(overrides: { [string]: any }): number
				local state = ViewFeel.new()
				local with = input(overrides)
				steps(state, with, 1)
				local wide = 0
				steps(state, with, 2, function(out)
					wide = math.max(wide, math.abs(out.Offset.X))
				end)
				return wide
			end
			local full = swing({ Velocity = RUNNING, Aiming = 1, Stride = false, StrideK = false })
			local reduced = swing({ Velocity = RUNNING, Aiming = 1, Stride = false, StrideK = false, Motion = 0.4 })
			local sights = swing({ Velocity = RUNNING, Aiming = 1, Zoom = 1, Stride = false, StrideK = false })
			t.expect(full).toBeGreaterThan(0.03)
			t.expect(reduced / full).toBeCloseTo(0.4, 0.06)
			t.expect(sights / full).toBeLessThan(0.45)
		end)
	end)

	t.describe("on the real rig (FpsViewModel)", function()
		local TIPS = ShotVfxConfig.MuzzleShot.Tips
		local CAMERA = CFrame.new(0, 800, 0)
		local K = 2 * math.tan(math.rad(40))

		-- A point's place on screen: x right and y DOWN of the crosshair, in screen heights (80 degrees vertical).
		local function screen(world: Vector3): (number, number)
			local q = CAMERA:PointToObjectSpace(world)
			return q.X / -q.Z / K, -q.Y / -q.Z / K
		end

		local function rigged(body: (view: any, step: (velocity: Vector3) -> CFrame?, folder: Folder, setTrigger: (boolean) -> ()) -> ())
			local folder = Instance.new("Folder")
			folder.Name = "ViewFeelSpec"
			folder.Archivable = false
			folder.Parent = Workspace
			local trigger = false
			local view = FpsViewModel.new({
				Parent = function(): Instance?
					return folder
				end,
				IsTriggerDown = function(): boolean
					return trigger
				end,
			})
			local phase = 0
			local function step(velocity: Vector3): CFrame?
				local speed = Vector2.new(velocity.X, velocity.Z).Magnitude
				phase = (phase + speed / 60 * 0.125 * math.pi) % (2 * math.pi)
				return view:Step({
					Camera = CAMERA,
					Dt = 1 / 60,
					WeaponId = "InkAK",
					Velocity = velocity,
					Zoomed = false,
					Clearance = nil,
					Length = 2,
					MuzzleOffset = Vector3.new(0, 0.5, -2),
					Inspect = nil,
					Center = Vector3.new(0, 0.3, -0.7),
					Support = Vector3.new(-0.2, 0.25, -1.1),
					FieldOfView = 80,
					ReloadEndsAt = nil,
					Now = 100,
					Grounded = true,
					Aiming = 0,
					Stride = phase,
					StrideK = math.clamp(speed / 24, 0, 1),
					TopSpeed = TOP,
					Motion = 1,
				})
			end
			local ok, problem = pcall(body, view, step, folder, function(down: boolean)
				trigger = down
			end)
			view:Destroy()
			folder:Destroy()
			if not ok then
				error(problem, 0)
			end
		end

		t.it("the carry lays the gun low across the view, the left forearm under it; the arm joints are the rig's own again after", function()
			if not (ViewFeel.part("Carry") and FpsViewModel.armSolver() and FpsViewModel.switches().Enabled) then
				return
			end
			rigged(function(view, step, folder)
				local hip = step(Vector3.zero)
				if hip == nil then
					return -- no rig templates in this place
				end
				local rig = folder:FindFirstChild("FpsViewModel_AutoBlaster") :: Model
]==]
if #piece ~= 6991 or sum(piece) ~= 2852450905 then return "ViewFeel.spec: piece 2 MISMATCH " .. #piece .. " " .. sum(piece) end
table.insert(parts, piece)
return "ViewFeel.spec: piece 2 ok (" .. #parts .. " of 4)"
