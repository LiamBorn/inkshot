--!strict
--[[
	InspectThird — the Showcase inspect as the inspecting player sees it in the 3RD PERSON match view (2026-11-11, the
	user: "build the Weapon Inspect for players that are in 3rd person also"; reference/weapon_inspect/build/third/
	CHANGES.md; numbers InspectConfig.Showcase.Third). Pure rules, stepped by WeaponController every frame:

	* standing still while the inspect plays, before its Return beat, ENGAGES it: the body is to face the camera
	  (Face = the camera's yaw at that moment + pi + FaceOffset, kept until it lets go, so the player can look round
	  their character) and the camera comes in close (Camera eases to 1 over CameraIn, smoothstep);
	* moving (faster than MoveSpeed), the Return beat, the end of the inspect or first person LET GO: Face = nil (the
	  animator turns the body back) and Camera eases to 0 over CameraOut (`Out` seconds for a cut-short inspect);
	* standing again (slower than StopSpeed for StopTime) engages again, facing the camera where it is by then;
	* (2026-11-12, seen live: a wall behind the player left the lens 1.8 studs from the head) it needs ROOM behind the
	  player: Input.Room = the boom the close-up would get (CameraController:GetCloseUpRoom). Under LetGoRoom it is
	  TIGHT (never engages, lets go if it had), from MinRoom it is roomy again, in between it keeps what it was. Room
	  not known (nil) = roomy.
	Only the player's own view: nothing is sent to the server, other players see the chest hold on the real facing.

	  InspectThird.enabled(): boolean      InspectConfig's attribute ThirdShow (boolean), else Showcase.Third.Enabled
	  InspectThird.numbers(): any          InspectConfig.Showcase.Third (nil on an older InspectConfig: always off)
	  InspectThird.new(): State
	  InspectThird.step(state, input, numbers?, enabled?): State   `numbers` / `enabled` replace the config (specs,
	                                       Studio tuning)
	  InspectThird.reset(state)
	State.Face: number? (world yaw, radians, CameraController's convention) · State.Camera: 0..1 (eased, times the
	third-person share) · State.Engaged / State.Moving / State.Tight
	Owner: weapon inspect build (lead), 2026-11-11.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InspectConfig = require(ReplicatedStorage.Shared.Config.InspectConfig)

export type State = {
	Engaged: boolean,
	Moving: boolean,
	Slow: number, -- seconds the speed has been under StopSpeed
	Tight: boolean, -- (2026-11-12) no room behind the player for the close-up
	Face: number?, -- the yaw the body faces while engaged
	Close: number, -- 0..1 the close-up, linear in time
	Camera: number, -- 0..1 the close-up, eased (smoothstep) and scaled by the third-person share
}

export type Input = {
	Dt: number,
	Active: boolean, -- a Showcase inspect plays
	Held: boolean, -- ... and its Return beat has not come yet (InspectGate.CameraHeld)
	Third: number, -- 0..1 how much of the view is third person (1 - CameraController:GetFirstPersonBlend())
	Speed: number, -- the player's horizontal speed, studs/s
	AimYaw: number, -- the camera's yaw, radians
	Out: number?, -- seconds the close-up takes to ease out (nil: CameraOut)
	Room: number?, -- (2026-11-12) studs of boom the close-up would get right now (nil: not known, roomy)
}

local InspectThird = {}

local TAU = 2 * math.pi

local function wrap(angle: number): number
	return (angle + math.pi) % TAU - math.pi
end

function InspectThird.numbers(): any
	return (InspectConfig.Showcase :: any).Third
end

function InspectThird.enabled(): boolean
	local numbers = InspectThird.numbers()
	if numbers == nil then
		return false
	end
	local value = ReplicatedStorage.Shared.Config.InspectConfig:GetAttribute("ThirdShow")
	if type(value) == "boolean" then
		return value
	end
	return numbers.Enabled == true
end

function InspectThird.new(): State
	return { Engaged = false, Moving = false, Slow = 0, Tight = false, Face = nil, Close = 0, Camera = 0 }
end

function InspectThird.reset(state: State)
	state.Engaged, state.Moving, state.Slow, state.Face, state.Close, state.Camera = false, false, 0, nil, 0, 0
	state.Tight = false
end

function InspectThird.step(state: State, input: Input, numbers: any?, enabled: boolean?): State
	local c = if numbers ~= nil then numbers else InspectThird.numbers()
	if c == nil then
		InspectThird.reset(state)
		return state
	end
	local on = if enabled ~= nil then enabled else InspectThird.enabled()
	local dt = if input.Dt > 0 then input.Dt else 0
	-- moving or standing, with a little memory so a nudge does not flip it
	local speed = input.Speed
	if speed ~= speed then
		speed = 0
	end
	if speed > c.MoveSpeed then
		state.Moving = true
		state.Slow = 0
	elseif speed < c.StopSpeed then
		state.Slow += dt
		if state.Slow >= c.StopTime then
			state.Moving = false
		end
	else
		state.Slow = 0
	end
	local third = math.clamp(input.Third, 0, 1)
	-- (2026-11-12) room behind the player: tight under LetGoRoom, roomy again from MinRoom, in between what it was
	local room = input.Room
	local minRoom = c.MinRoom
	if room == nil or room ~= room or type(minRoom) ~= "number" then
		state.Tight = false
	elseif room < (if type(c.LetGoRoom) == "number" then math.min(c.LetGoRoom, minRoom) else minRoom) then
		state.Tight = true
	elseif room >= minRoom then
		state.Tight = false
	end
	local engaged = on and input.Active and input.Held and third >= 0.5 and not state.Moving and not state.Tight
	if engaged and not state.Engaged then
		state.Face = wrap(input.AimYaw + math.pi + c.FaceOffset)
	elseif not engaged then
		state.Face = nil
	end
	state.Engaged = engaged
	local close = state.Close
	if engaged then
		close = math.min(1, close + dt / math.max(c.CameraIn, 1e-3))
	else
		close = math.max(0, close - dt / math.max(input.Out or c.CameraOut, 1e-3))
	end
	state.Close = close
	state.Camera = close * close * (3 - 2 * close) * third
	return state
end

return table.freeze(InspectThird)
