--!strict
--[[
	InputCamera/ViewFeel (2026-11-11, first-person polish; reference/fps_polish/REVIEW.md, CHANGES.md; the user: "Review
	the entire 1st person FPS system w/ camera movement and polish it": the running animation, the shooting animation),
	Edit mode: how the first-person arms and gun move (CharacterVisualController/ViewFeel, pure) and the same on the
	real rig (FpsViewModel).
	* the low carry at a run: when it starts, how fast it comes and goes, the trigger frame, what holds the gun up;
	* SMOOTHNESS by measurement, sampled at 240 Hz: at a steady run the gun never moves or turns faster than its limit
	  and its speed never steps (no jolt); the way into the carry keeps inside its own limits;
	* a round's kick: back and up by the gun's numbers, home by itself, clamped under rapid fire;
	* the turn lag, the landing dip, the quick draw, the VIEW MOTION factor;
	* on the real rig: the carry lays the gun low across the view with the left forearm under it, the arm joints are
	  the rig's own again afterwards, a kick pulls the visible gun back, a quick draw skips the Equip; the wiring.
	Cases for a part that is switched off live (ViewFeelConfig's attributes) pass without checking.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Recoil = require(ReplicatedStorage.Shared.Weapons.Recoil)
local ShotVfxConfig = require(ReplicatedStorage.Shared.Config.ShotVfxConfig) :: any
local Spring = require(ReplicatedStorage.Shared.Utilities.Spring)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local FpsViewModel = require(Controllers.CharacterVisualController.FpsViewModel)
local ViewFeel = require(Controllers.CharacterVisualController.ViewFeel)

local FEEL = ViewFeel.Config
local CARRY = FEEL.Carry
local TOP = 26.4
local GRIP = Vector3.new(0.751, -1.268, -1.236) -- the AK's Grip at the hip, camera space, 80 degrees vertical
local RUNNING = Vector3.new(0, 0, -TOP)
local GUNS = { "InkAK", "InkBurstRifle", "InkPistol", "InkShotgun", "InkSniper", "InkRPG" }

local function readSource(instance: Instance): string?
	local ok, source = pcall(function(): any
		return (instance :: any).Source
	end)
	return if ok and type(source) == "string" then source else nil
end

local function input(overrides: { [string]: any }?): ViewFeel.Input
	local base: any = {
		Dt = 1 / 60,
		Camera = CFrame.new(0, 10, 0),
		Velocity = Vector3.zero,
		Grounded = true,
		Zoom = 0,
		Aiming = 0,
		TriggerDown = false,
		Reloading = false,
		Calm = false,
		Stride = 0, -- no stride swing unless a case asks for the feel's own clock (Stride = false)
		StrideK = 0,
		TopSpeed = TOP,
		Grip = GRIP,
		FovScale = 1,
		Motion = 1,
		Solver = true,
	}
	for key, value in overrides or {} do
		if value == false and (key == "Stride" or key == "StrideK") then
			base[key] = nil
		else
			base[key] = value
		end
	end
	return base
end

local function steps(state: ViewFeel.State, with: ViewFeel.Input, seconds: number, each: ((ViewFeel.Output, number) -> ())?)
	local count = math.floor(seconds / with.Dt + 0.5)
	for index = 1, count do
		local out = ViewFeel.step(state, with)
		if each ~= nil then
			each(out, index)
		end
	end
end

-- A turn's size in degrees. From ToOrientation: ToAxisAngle loses small angles in single precision.
local function degrees(turn: CFrame): number
	local x, y, z = turn:ToOrientation()
	return math.deg(math.sqrt(x * x + y * y + z * z))
end

-- Peak speeds and the biggest step of each speed between two samples, while `with` is stepped for `seconds`.
local function measure(state: ViewFeel.State, with: ViewFeel.Input, seconds: number): { Move: number, Turn: number, MoveStep: number, TurnStep: number }
	local dt = with.Dt
	local lastOffset, lastTurn = state.Out.Offset, state.Out.Turn
	local lastMove: number?, lastSpin: number? = nil, nil
	local result = { Move = 0, Turn = 0, MoveStep = 0, TurnStep = 0 }
	steps(state, with, seconds, function(out)
		local move = (out.Offset - lastOffset).Magnitude / dt
		local spin = degrees(lastTurn:ToObjectSpace(out.Turn)) / dt
		result.Move = math.max(result.Move, move)
		result.Turn = math.max(result.Turn, spin)
		if lastMove ~= nil and lastSpin ~= nil then
			result.MoveStep = math.max(result.MoveStep, math.abs(move - lastMove))
			result.TurnStep = math.max(result.TurnStep, math.abs(spin - lastSpin))
		end
		lastMove, lastSpin = move, spin
		lastOffset, lastTurn = out.Offset, out.Turn
	end)
	return result
end

return function(t: TestKit.Context)
	ViewFeel.refresh()

	t.describe("switches", function()
		t.it("the config ships with the feel and every part on", function()
			t.expect(FEEL.Enabled).toBe(true)
			for _, name in { "Run", "Carry", "Fire", "Sway", "Inertia", "Breath", "Draw", "SquidEye", "HeadBob" } do
				t.expect(FEEL.Parts[name]).toBe(true)
			end
			t.expect(CARRY.OutOmega).toBeGreaterThan(CARRY.InOmega) -- up faster than down
			t.expect(CARRY.Leave).toBeLessThan(CARRY.From)
		end)
	end)

	t.describe("standing still", function()
		t.it("the gun only breathes: under 2 hundredths of a stud, no carry", function()
			if not ViewFeel.enabled() then
				return
			end
			local state = ViewFeel.new()
			local far, turned = 0, 0
			steps(state, input(), 6, function(out)
				far = math.max(far, out.Offset.Magnitude)
				turned = math.max(turned, degrees(out.Turn))
				t.expect(out.Carry).toBe(0)
			end)
			t.expect(far).toBeLessThan(0.02)
			t.expect(turned).toBeLessThan(0.6)
		end)
	end)

	t.describe("the low carry at a run", function()
		t.it("starts after Delay at a run, is down in a third of a second, and puts the Grip on its spot turned across the body", function()
			if not ViewFeel.part("Carry") then
				return
			end
			local state = ViewFeel.new()
			local running = input({ Velocity = RUNNING })
			steps(state, running, CARRY.Delay - 2 / 60)
			t.expect(state.Run).toBe(0) -- a short burst of speed never drops the gun
			steps(state, running, 2 / 60 + 0.3)
			t.expect(state.Run).toBeGreaterThan(0.9)
			steps(state, running, 0.6)
			t.expect(state.Run).toBeGreaterThan(0.995)
			local out = state.Out
			t.expect(out.Carry).toBeCloseTo(1, 0.01)
			-- the Grip lands on Carry.Grip (the body's inertia trails it a little), the gun turned by Carry.Angles
			t.expect(((GRIP + out.Offset) - CARRY.Grip).Magnitude).toBeLessThan(0.12)
			local a = CARRY.Angles
			local want = CFrame.fromOrientation(math.rad(a.X), math.rad(a.Y), math.rad(a.Z))
			t.expect(degrees(want:ToObjectSpace(out.Turn))).toBeLessThan(2)
			-- muzzle to the left: a point ahead on the barrel ends up left of the Grip
			t.expect(out.Turn:VectorToWorldSpace(Vector3.new(0, 0, -2)).X).toBeLessThan(-1.5)
		end)

		t.it("a rig with its own carry (the pistol) goes to that spot and turn instead", function()
			if not ViewFeel.part("Carry") then
				return
			end
			local pose = CARRY.Rigs.Blaster
			local state = ViewFeel.new()
			steps(state, input({ Velocity = RUNNING, Pose = pose }), 1.5)
			local out = state.Out
			t.expect(((GRIP + out.Offset) - pose.Grip).Magnitude).toBeLessThan(0.12)
			local a = pose.Angles
			t.expect(degrees(CFrame.fromOrientation(math.rad(a.X), math.rad(a.Y), math.rad(a.Z)):ToObjectSpace(out.Turn))).toBeLessThan(2)
			t.expect(a.Y).toBeLessThan(CARRY.Angles.Y) -- turned less than a long gun
			t.expect(out.Carry).toBeCloseTo(1, 0.01)
		end)

		t.it("without the arm solver it is only a small tuck and the arms are left alone", function()
			if not ViewFeel.part("Carry") then
				return
			end
			local state = ViewFeel.new()
			steps(state, input({ Velocity = RUNNING, Solver = false }), 1.5)
			t.expect(state.Run).toBeGreaterThan(0.99)
			t.expect(state.Out.Carry).toBe(0)
			t.expect(degrees(state.Out.Turn)).toBeLessThan(15)
			t.expect(state.Out.Offset.Magnitude).toBeLessThan(0.3)
		end)

		t.it("the trigger brings it up at once: FireSnap of it is left on that very frame, nothing a tenth of a second later", function()
			if not ViewFeel.part("Carry") then
				return
			end
			local state = ViewFeel.new()
			steps(state, input({ Velocity = RUNNING }), 1.5)
			local firing = input({ Velocity = RUNNING, TriggerDown = true })
			ViewFeel.step(state, firing)
			t.expect(state.Run).toBeLessThanOrEqual(CARRY.FireSnap)
			steps(state, firing, 0.1)
			t.expect(state.Run).toBeLessThan(0.03)
			steps(state, firing, 2)
			t.expect(state.Run).toBe(0) -- held: it stays up, at a run or not
			-- let go without a shot: down again after Delay
			local running = input({ Velocity = RUNNING })
			steps(state, running, CARRY.Delay - 2 / 60)
			t.expect(state.Run).toBe(0)
			steps(state, running, 0.5)
			t.expect(state.Run).toBeGreaterThan(0.9)
		end)

		t.it("a round, a held aim, the sights, a reload, an inspect and slowing down all keep or bring the gun up", function()
			if not ViewFeel.part("Carry") then
				return
			end
			local running = input({ Velocity = RUNNING })
			-- a round holds it up for FireHold, then Delay
			local shot = ViewFeel.new()
			steps(shot, running, 1.5)
			ViewFeel.shot(shot, nil)
			steps(shot, running, 0.15)
			t.expect(shot.Run).toBeLessThan(0.02)
			steps(shot, running, CARRY.FireHold + CARRY.Delay - 0.15 - 3 / 60)
			t.expect(shot.Run).toBeLessThan(0.02)
			steps(shot, running, 0.5)
			t.expect(shot.Run).toBeGreaterThan(0.9)
			for _, hold in { { Aiming = 1 }, { Zoom = 1 }, { Reloading = true }, { Calm = true } } do
				local state = ViewFeel.new()
				local held: { [string]: any } = { Velocity = RUNNING }
				for key, value in hold :: any do
					held[key] = value
				end
				steps(state, input(held), 2)
				t.expect(state.Run).toBe(0)
			end
			-- slowing under Leave of the top speed ends it within 0.15 s of the Grace (2026-11-12)
			local slow = ViewFeel.new()
			steps(slow, running, 1.5)
			steps(slow, input({ Velocity = RUNNING * (CARRY.Leave - 0.05) }), (CARRY.Grace or 0) + 0.15)
			t.expect(slow.Run).toBeLessThan(0.05)
			-- between Leave and From it neither starts nor ends
			local between = ViewFeel.new()
			steps(between, input({ Velocity = RUNNING * ((CARRY.Leave + CARRY.From) / 2) }), 2)
			t.expect(between.Run).toBe(0)
		end)

		-- (2026-11-12, live pass) the root's own velocity dips for a frame or two on seams and steps while the run goes on:
		-- each dip used to drop the gun out of the carry for half a second
		t.it("a dip of the body's speed for a frame or two does not drop the carry; a slow-down that lasts does", function()
			if not ViewFeel.part("Carry") then
				return
			end
			local running = input({ Velocity = RUNNING })
			local dip = input({ Velocity = RUNNING * 0.25 })
			local state = ViewFeel.new()
			steps(state, running, 1.5)
			t.expect(state.Run).toBeGreaterThan(0.99)
			local lowest = 1
			local function note()
				lowest = math.min(lowest, state.Run)
			end
			for _ = 1, 12 do -- dips of 1, 2 and 3 frames a quarter second apart, as the live pass saw them
				for frames = 1, 3 do
					steps(state, dip, frames / 60, note)
					steps(state, running, 0.25, note)
				end
			end
			print(string.format("[ViewFeel] 36 dips of 1 to 3 frames in a run: the carry never under %.3f", lowest))
			t.expect(lowest).toBeGreaterThan(0.99)
			-- a dip does not restart the delay before the carry either
			local entering = ViewFeel.new()
			steps(entering, running, CARRY.Delay * 0.5)
			steps(entering, dip, 2 / 60)
			steps(entering, running, CARRY.Delay * 0.5 + 0.25)
			t.expect(entering.Run).toBeGreaterThan(0.7)
			-- a real slow-down: nothing for Grace, then up as fast as before
			local slow = ViewFeel.new()
			steps(slow, running, 1.5)
			steps(slow, dip, CARRY.Grace - 1 / 60)
			t.expect(slow.Run).toBeGreaterThan(0.99)
			steps(slow, dip, 0.15 + 1 / 60)
			t.expect(slow.Run).toBeLessThan(0.05)
		end)
	end)

	t.describe("smoothness (240 Hz)", function()
		t.it("a steady run in the carry: the gun pumps with the stride, never faster than its limits, and never jolts", function()
			if not (ViewFeel.part("Carry") and ViewFeel.part("Run")) then
				return
			end
			local state = ViewFeel.new()
			local running = input({ Dt = 1 / 240, Velocity = RUNNING, Stride = false, StrideK = false })
			steps(state, running, 2) -- into the carry, the bob at full strength
			local m = measure(state, running, 3)
			print(string.format("[ViewFeel] carry at a run: moves up to %.2f studs/s (step %.3f), turns up to %.1f deg/s (step %.2f)", m.Move, m.MoveStep, m.Turn, m.TurnStep))
			t.expect(m.Move).toBeGreaterThan(0.8) -- it really pumps
			t.expect(m.Move).toBeLessThan(2.6)
			t.expect(m.Turn).toBeLessThan(75)
			t.expect(m.MoveStep).toBeLessThan(0.2)
			t.expect(m.TurnStep).toBeLessThan(5)
		end)

		t.it("going down into the carry and walking at the hip stay inside their limits", function()
			if not (ViewFeel.part("Carry") and ViewFeel.part("Run")) then
				return
			end
			local state = ViewFeel.new()
			local running = input({ Dt = 1 / 240, Velocity = RUNNING, Stride = false, StrideK = false })
			local m = measure(state, running, 1.2)
			print(string.format("[ViewFeel] into the carry: moves up to %.2f studs/s (step %.3f), turns up to %.0f deg/s (step %.1f)", m.Move, m.MoveStep, m.Turn, m.TurnStep))
			t.expect(m.Turn).toBeLessThan(430) -- 64 degrees in about a quarter of a second
			t.expect(m.TurnStep).toBeLessThan(95)
			t.expect(m.Move).toBeLessThan(6)
			t.expect(m.MoveStep).toBeLessThan(1.2)
			-- at the hip (firing on the move): a small stride swing
			local hip = ViewFeel.new()
			local walking = input({ Dt = 1 / 240, Velocity = RUNNING, Aiming = 1, Stride = false, StrideK = false })
			steps(hip, walking, 1)
			local w = measure(hip, walking, 3)
			print(string.format("[ViewFeel] hip at a run: moves up to %.2f studs/s (step %.3f), turns up to %.1f deg/s (step %.2f)", w.Move, w.MoveStep, w.Turn, w.TurnStep))
			t.expect(w.Move).toBeGreaterThan(0.2)
			t.expect(w.Move).toBeLessThan(1)
			t.expect(w.Turn).toBeLessThan(30)
			t.expect(w.MoveStep).toBeLessThan(0.08)
			t.expect(w.TurnStep).toBeLessThan(2.5)
		end)
	end)

	t.describe("a round's kick", function()
		for _, id in GUNS do
			t.it(id .. ": back and up by its own numbers on a 60 Hz screen, home by itself, exactly at rest after", function()
				if not ViewFeel.part("Fire") then
					return
				end
				local profile = Recoil.get(id) :: any
				local kick = Recoil.shot(profile, { Seed = 11, Charge = 1 })
				local state = ViewFeel.new()
				local still = input()
				ViewFeel.step(state, still)
				ViewFeel.shot(state, kick)
				local back, rise, homeAt = 0, 0, nil :: number?
				steps(state, still, 1.5, function(out, index)
					back = math.max(back, state.KickMove.Z)
					rise = math.max(rise, state.KickTurn.X)
					if homeAt == nil and index > 2 and state.KickMove.Z < 0.1 * back then
						homeAt = index / 60
					end
				end)
				print(string.format("[ViewFeel] %s kick: back %.3f of %.3f studs, rise %.1f of %.1f deg, 90 %% home at %.2f s", id, back, kick.Back, math.deg(rise), math.deg(kick.Rise), homeAt or -1))
				t.expect(back).toBeGreaterThan(kick.Back * 0.7) -- the peak falls between two frames: most of it shows
				t.expect(back).toBeLessThanOrEqual(kick.Back * 1.03)
				t.expect(rise).toBeGreaterThan(kick.Rise * 0.7)
				t.expect(rise).toBeLessThanOrEqual(kick.Rise * 1.03)
				t.expect(homeAt).never.toBeNil()
				t.expect(homeAt :: number).toBeLessThan(6.5 / profile.GunOmega + 0.06)
				t.expect(state.KickMove).toBe(Vector3.zero)
				t.expect(state.KickTurn).toBe(Vector3.zero)
			end)
		end

		t.it("pulls the gun back along its barrel and tips the muzzle up; the side kick goes the way its sign says", function()
			if not ViewFeel.part("Fire") then
				return
			end
			local state = ViewFeel.new()
			local still = input()
			ViewFeel.step(state, still)
			local kick = table.clone(Recoil.shot(Recoil.get("InkShotgun") :: any, nil)) :: any
			kick.Side = math.rad(2)
			ViewFeel.shot(state, kick)
			steps(state, still, 3 / 60)
			local out = state.Out
			t.expect(out.Offset.Z).toBeGreaterThan(0.1) -- toward the eye
			local tip = out.Turn:VectorToWorldSpace(Vector3.new(0, 0, -2))
			t.expect(tip.Y).toBeGreaterThan(0.05) -- muzzle up
			t.expect(tip.X).toBeGreaterThan(0.01) -- Side + = muzzle to the right
		end)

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
				local rightJoint = rig:FindFirstChild("RightArmJoint", true) :: Motor6D
				local leftJoint = rig:FindFirstChild("LeftArmJoint", true) :: Motor6D
				local rightRest, leftRest = rightJoint.C0, leftJoint.C0
				local hipX, hipY = screen((hip :: CFrame):PointToWorldSpace(TIPS.InkAK))
				t.expect(hipX).toBeGreaterThan(0.05) -- at the hip the muzzle is right of the crosshair
				local grip: CFrame = hip :: CFrame
				for _ = 1, 150 do
					grip = step(RUNNING) :: CFrame
				end
				t.expect(view:Inspect().Feel.Run).toBeGreaterThan(0.99)
				local tipX, tipY = screen(grip:PointToWorldSpace(TIPS.InkAK))
				local gripX, gripY = screen(grip.Position)
				print(string.format("[ViewFeel] AK carry on screen: muzzle (%.2f, %.2f), grip (%.2f, %.2f); hip muzzle (%.2f, %.2f)", tipX, tipY, gripX, gripY, hipX, hipY))
				t.expect(tipX).toBeLessThan(-0.2) -- the muzzle well left of the crosshair ...
				t.expect(tipX).toBeGreaterThan(-0.7) -- ... and on the screen
				t.expect(tipY).toBeGreaterThan(0.08) -- below it
				t.expect(tipY).toBeLessThan(0.4)
				t.expect(gripY).toBeGreaterThan(0.35) -- the grip down by the bottom edge
				t.expect(gripX).toBeGreaterThan(tipX + 0.3) -- the gun lies across, not along, the view
				local left = rig:FindFirstChild("LeftArm") :: BasePart
				local right = rig:FindFirstChild("RightArm") :: BasePart
				local leftX, leftY = screen((left.CFrame * CFrame.new(0, 0, -left.Size.Z / 2)).Position)
				t.expect(leftX).toBeLessThan(0.02) -- the left hand under the gun's front, left of the middle
				t.expect(leftX).toBeGreaterThan(-0.55)
				t.expect(leftY).toBeGreaterThan(0.2)
				t.expect(leftY).toBeLessThan(0.55)
				-- both blocks point back at shoulders below and behind the lens (not across the view)
				for _, arm in { left, right } do
					local back = CAMERA:PointToObjectSpace((arm.CFrame * CFrame.new(0, 0, arm.Size.Z / 2)).Position)
					t.expect(back.Y).toBeLessThan(-2)
					t.expect(back.Z).toBeGreaterThan(1)
				end
				t.expect(rightJoint.C0 == rightRest).toBe(false) -- the solver holds the joints during the carry
				for _ = 1, 40 do
					step(Vector3.zero)
				end
				t.expect(view:Inspect().Feel.Run).toBe(0)
				t.expect(rightJoint.C0).toBe(rightRest)
				t.expect(leftJoint.C0).toBe(leftRest)
			end)
		end)

		t.it("the trigger frame leaves a raised gun, a kick pulls the visible gun back, a quick draw skips the Equip", function()
			if not (ViewFeel.enabled() and FpsViewModel.switches().Enabled) then
				return
			end
			rigged(function(view, step, _folder, setTrigger)
				if step(Vector3.zero) == nil then
					return
				end
				for _ = 1, 150 do
					step(RUNNING)
				end
				setTrigger(true)
				step(RUNNING)
				if ViewFeel.part("Carry") then
					t.expect(view:Inspect().Feel.Run).toBeLessThanOrEqual(CARRY.FireSnap)
				end
				setTrigger(false)
				for _ = 1, 30 do
					step(Vector3.zero)
				end
				local before = CAMERA:PointToObjectSpace((step(Vector3.zero) :: CFrame).Position)
				view:OnShot(Recoil.shot(Recoil.get("InkShotgun") :: any, nil))
				local nearest = before.Z
				for _ = 1, 6 do
					nearest = math.max(nearest, CAMERA:PointToObjectSpace((step(Vector3.zero) :: CFrame).Position).Z)
				end
				if ViewFeel.part("Fire") then
					t.expect(nearest - before.Z).toBeGreaterThan(0.2) -- toward the eye
					t.expect(view:Inspect().Stats.Kicks).toBe(1)
				end
				view:OnShot(nil) -- a round without a kick (recoil profiles off) is still a round
				t.expect(view:Inspect().Stats.Shots).toBe(2)
				-- squid form and back with the same gun
				view:Hide()
				view:MarkQuickDraw("InkAK")
				step(Vector3.zero)
				local state = view:Inspect()
				if ViewFeel.part("Draw") then
					t.expect(state.Stats.QuickDraws).toBe(1)
					t.expect(state.Playing.Equip).toBe(false)
					t.expect(state.Feel.Draw).toBeGreaterThan(0.9)
				end
				t.expect(state.Playing.Idle).toBe(true)
				-- a real draw (no mark: a respawn, entering first person) plays the Equip
				view:Hide()
				step(Vector3.zero)
				t.expect(view:Inspect().Stats.QuickDraws).toBe(state.Stats.QuickDraws)
				t.expect(view:Inspect().Playing.Equip).toBe(true)
				-- a mark for another gun does not count
				view:Hide()
				view:MarkQuickDraw("InkSniper")
				step(Vector3.zero)
				t.expect(view:Inspect().Stats.QuickDraws).toBe(state.Stats.QuickDraws)
			end)
		end)

		t.it("CharacterVisualController feeds the feel and marks the quick draw", function()
			local source = readSource(Controllers.CharacterVisualController)
			if source == nil then
				return -- Source is readable in Edit-mode runs only
			end
			for _, line in {
				"local stridePhase, strideStrength = CameraController:GetFirstPersonStride()",
				"\t\tGrounded = kid.Grounded > 0.5,\n\t\tAiming = kid.AimBlend,\n\t\tStride = stridePhase,\n\t\tStrideK = strideStrength,",
				"TopSpeed = PlayerConfig.Movement.Run.TopSpeed,",
				"Motion = (require(script.ViewMotion) :: any).scale(),",
				"fpsView:MarkQuickDraw(puppet.WeaponModelId)",
				'return input:IsDown("Fire") == true and input:GetContext() == "Gameplay"',
			} do
				t.expect(string.find(source, line, 1, true)).never.toBeNil()
			end
			local view = readSource(Controllers.CharacterVisualController.FpsViewModel) :: string
			t.expect(string.find(view, "local feel = ViewFeel.step(self._feel, feelInput)", 1, true)).never.toBeNil()
			t.expect(string.find(view, "self:_carryArms(rig, input, grip, carried)", 1, true)).never.toBeNil()
		end)
	end)
end
