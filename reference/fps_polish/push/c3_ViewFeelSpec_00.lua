local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
_G.FPP = _G.FPP or {}
local key = "ViewFeel.spec"
if 0 == 0 then _G.FPP[key] = {} end
local parts = _G.FPP[key]
if parts == nil or #parts ~= 0 then return "ViewFeel.spec: piece 0 out of order (have " .. tostring(parts and #parts) .. ")" end
local piece = [==[--!strict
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

		t.it("without the arm solver it is only a small tuck and the arms are left alone", function()
			if not ViewFeel.part("Carry") then
				return
			end
]==]
if #piece ~= 6974 or sum(piece) ~= 2885458045 then return "ViewFeel.spec: piece 0 MISMATCH " .. #piece .. " " .. sum(piece) end
table.insert(parts, piece)
return "ViewFeel.spec: piece 0 ok (" .. #parts .. " of 4)"
