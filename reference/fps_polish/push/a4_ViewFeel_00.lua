local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
_G.FPP = _G.FPP or {}
local key = "ViewFeel"
if 0 == 0 then _G.FPP[key] = {} end
local parts = _G.FPP[key]
if parts == nil or #parts ~= 0 then return "ViewFeel: piece 0 out of order (have " .. tostring(parts and #parts) .. ")" end
local piece = [==[--!strict
--[[
	ViewFeel — how the first-person arms and gun MOVE, pure (2026-11-11, first-person polish; the user: "Review the
	entire 1st person FPS system w/ camera movement and polish it ... taking inspiration of Roblox Rivals ... polishing
	the Running Animation ... the shooting animation ... Adding recoil to all the weapons"; numbers:
	Shared/Config/ViewFeelConfig, per-gun kicks: Shared/Config/RecoilConfig; reference/fps_polish/REVIEW.md).

	FpsViewModel placed the template's rig rigidly in front of the camera: the hip spot, the sights, the template's
	0.05-stud bob on its own clock and a wall pull, nothing else. Every layer the 2026-10-11 walk polish gave the
	hands-free ViewGun (sway, inertia, the stride on the eye's clock, the landing dip, breathing) was lost for the six
	guns when they moved onto the rig on 2026-11-03. This module gives the rig those layers back and adds the run
	carry, the per-gun shot kick and the quick draw. One step per frame returns how the rig moves from its hip place:

		Offset   the Grip's move in camera space (studs)
		Turn     the rig's turn about the Grip, in the camera's axes
		Carry    0..1 how far the low carry is on (FpsViewModel lets the arm blocks follow their hand points by it)

	Layers (each behind a ViewFeelConfig.Parts switch, see that module's header for what the RIVALS clip showed):
	stride swing on the eye's stride clock (Run), the low carry at a run (Carry), the shot's kick (Fire: shot()), the
	turn lag (Sway), velocity lag / strafe roll / landing dip (Inertia), breathing (Breath), the quick draw out of squid
	form (Draw: draw()). Aiming down sights keeps a small share of every layer; `Calm` (an inspect or a melee swing owns
	the gun) fades all of them; `Motion` (the VIEW MOTION setting) scales the ones that only add life.

	Signs: pitch + = muzzle up, yaw + = muzzle left, roll + = top to the left (counter-clockwise seen from behind), the
	same as the camera's own (CameraMath / FirstPerson).
	Owner: first-person polish build (2026-11-11).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local Spring = require(ReplicatedStorage.Shared.Utilities.Spring)

local CONFIG_SCRIPT = ReplicatedStorage.Shared.Config.ViewFeelConfig
local FEEL = require(CONFIG_SCRIPT) :: any

local RUN = FEEL.Run
local CARRY = FEEL.Carry
local FIRE = FEEL.Fire
local SWAY = FEEL.Sway
local INERTIA = FEEL.Inertia
local BREATH = FEEL.Breath
local DRAW = FEEL.Draw
local TAU = 2 * math.pi
local E = math.exp(1)
-- the head bob's clock (CameraController/FirstPerson.stepFeel): radians of stride per stud, half a cycle per step
local STRIDE_PER_STUD = CameraConfig.FirstPerson.BobFrequency * math.pi

export type State = {
	-- the turn lag
	LastYaw: number?,
	LastPitch: number,
	LagYaw: number, -- radians the gun is behind the view (+ = it points left of it)
	LagPitch: number,
	-- the stride (when the camera gives no clock)
	Phase: number,
	Bob: number,
	-- the carry
	Run: number, -- 0..1 on its spring
	RunV: number,
	RunTime: number, -- s at a run
	Running: boolean,
	Trigger: boolean, -- the trigger was down on the last step
	FireHold: number, -- s left before the carry may drop again
	-- the shot's kick: X = rise / unused, Y = side / up, Z = roll / back
	KickTurn: Vector3, -- radians: rise, yaw, roll
	KickTurnV: Vector3,
	KickMove: Vector3, -- studs: (0, up, back)
	KickMoveV: Vector3,
	KickOmega: number,
	KickZeta: number,
	-- the body's motion
	Lag: Vector3, -- studs, camera space
	LagV: Vector3,
	Tilt: Vector3, -- radians: pitch, yaw, roll
	TiltV: Vector3,
	Air: boolean,
	Fall: number,
	Breath: number, -- s on the breathing clock
	-- the quick draw: 1 = at its start, 0 = home
	Draw: number,
	DrawV: number,
	Calm: number,
	Out: Output,
}

export type Input = {
	Dt: number,
	Camera: CFrame, -- the rendered first-person camera
	Velocity: Vector3, -- the body's world velocity
	Grounded: boolean,
	Zoom: number, -- 0..1 toward the sights
	Aiming: number, -- 0..1 recent shots / a held aim (the animator's AimBlend)
	TriggerDown: boolean,
	Reloading: boolean,
	Calm: boolean, -- an inspect or a melee swing owns the gun
	Stride: number?, -- the eye's stride phase (radians); nil = the feel keeps its own
	StrideK: number?, -- 0..1 its strength
	TopSpeed: number, -- the run's top speed (studs/s)
	Grip: Vector3, -- the Grip in camera space where the rig holds it this frame
	FovScale: number, -- the carry's spot scale (1 at Carry.ReferenceFov)
	Motion: number, -- the VIEW MOTION factor, 0..1
	Solver: boolean, -- the arm blocks can follow their hand points
}

export type Output = {
	Offset: Vector3,
	Turn: CFrame,
	Carry: number,
}

-- What FpsViewModel.OnShot hands over (Shared/Weapons/Recoil.Kick's gun half).
export type Kick = {
	Back: number,
	Up: number,
	Rise: number,
	Side: number,
	Roll: number,
	GunOmega: number,
	GunZeta: number,
}

local ViewFeel = {}

ViewFeel.Config = FEEL

local function attribute(name: string): any
	local ok, value = pcall(function(): any
		return CONFIG_SCRIPT:GetAttribute(name)
	end)
	return if ok then value else nil
end

-- The switches, read from the attributes a few times a second (a frame asks for them a dozen times).
local PART_NAMES = { "Run", "Carry", "Fire", "Sway", "Inertia", "Breath", "Draw", "SquidEye", "HeadBob" }
local REFRESH = 0.25
local switches: { [string]: boolean } = {}
local switchesAt = -math.huge

-- Reads the switches again now (specs and DevBridges, right after they set an attribute).
function ViewFeel.refresh()
	switchesAt = os.clock()
	local master = attribute("Enabled")
	local enabled = if type(master) == "boolean" then master else FEEL.Enabled == true
	switches.Enabled = enabled
	for _, name in PART_NAMES do
		local live = attribute(name)
		switches[name] = enabled and (if type(live) == "boolean" then live else FEEL.Parts[name] == true)
	end
end

local function current(): { [string]: boolean }
	if os.clock() - switchesAt > REFRESH then
		ViewFeel.refresh()
	end
	return switches
end

-- The master switch: the config module's attribute Enabled, else ViewFeelConfig.Enabled.
function ViewFeel.enabled(): boolean
	return current().Enabled == true
end

-- One part's switch (off whenever the master is): the attribute of that name, else ViewFeelConfig.Parts.
function ViewFeel.part(name: string): boolean
	return current()[name] == true
end

function ViewFeel.new(): State
	return {
		LastYaw = nil,
		LastPitch = 0,
		LagYaw = 0,
		LagPitch = 0,
		Phase = 0,
		Bob = 0,
		Run = 0,
		RunV = 0,
		RunTime = 0,
		Running = false,
		Trigger = false,
		FireHold = 0,
		KickTurn = Vector3.zero,
		KickTurnV = Vector3.zero,
		KickMove = Vector3.zero,
		KickMoveV = Vector3.zero,
		KickOmega = 30,
		KickZeta = 1,
		Lag = Vector3.zero,
		LagV = Vector3.zero,
		Tilt = Vector3.zero,
		TiltV = Vector3.zero,
		Air = false,
		Fall = 0,
		Breath = 0,
		Draw = 0,
		DrawV = 0,
]==]
if #piece ~= 6997 or sum(piece) ~= 184006931 then return "ViewFeel: piece 0 MISMATCH " .. #piece .. " " .. sum(piece) end
table.insert(parts, piece)
return "ViewFeel: piece 0 ok (" .. #parts .. " of 3)"
