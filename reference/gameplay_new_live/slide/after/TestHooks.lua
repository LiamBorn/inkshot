--!strict
--[[
	TestHooks — Studio-only test hooks of MovementController for scripted playtests, exposed as the
	BindableFunction MovementController.DevBridge (execute_luau on the Client datamodel runs in
	another VM; invoking this BindableFunction runs in the game VM):

		local bridge = game.Players.LocalPlayer.PlayerScripts.Client.Controllers.MovementController.DevBridge
		bridge:Invoke("State")                                    -> snapshot table
		bridge:Invoke("Override", { Move = Vector3.new(0, 0, -1), Squid = true })   world-space move
		bridge:Invoke("Override", { Move = false, Squid = false })   clear one field (false = clear Move)
		bridge:Invoke("Clear")                                    -> clears every override
		bridge:Invoke("Jump", count?)                             -> queues jump presses
		bridge:Invoke("TraceStart")                               -> starts a transition trace
		bridge:Invoke("TraceRead", { Stop = true? })              -> { Entries, Peaks, Duration }
		bridge:Invoke("Slide")                                    -> MovementController:TrySlide() (GameplayNew slide)

	Overrides replace the real input only while set (Move: world-space vector, magnitude <= 1; Squid:
	the held state of the squid action). Never created outside Studio.
	Owner: Chat 06 (private helper of MovementController).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)

local MAX_ENTRIES = 600

export type Override = {
	Move: Vector3?,
	Squid: boolean?,
}

export type Bridge = {
	Override: Override,
	PendingJumps: number,
	Tracing: boolean,
	Record: (entry: { [string]: any }) -> (),
	NoteSpeed: (stateName: string, speed: number) -> (),
	TraceTime: () -> number,
	Destroy: () -> (),
}

local TestHooks = {}

-- `commands` (GameplayNew slide 2026-10-14): extra commands by name (MovementController's "Slide").
function TestHooks.new(parent: Instance, snapshot: () -> { [string]: any }, commands: { [string]: (args: any) -> any }?): Bridge?
	if not RunService:IsStudio() then
		return nil
	end
	local entries: { { [string]: any } } = {}
	local peaks: { [string]: number } = {}
	local traceStart = os.clock()

	local bridge: Bridge
	bridge = {
		Override = {},
		PendingJumps = 0,
		Tracing = false,
		Record = function(entry: { [string]: any })
			if bridge.Tracing and #entries < MAX_ENTRIES then
				table.insert(entries, entry)
			end
		end,
		NoteSpeed = function(stateName: string, speed: number)
			if bridge.Tracing and speed > (peaks[stateName] or 0) then
				peaks[stateName] = speed
			end
		end,
		TraceTime = function(): number
			return os.clock() - traceStart
		end,
		Destroy = function() end,
	}

	local function applyOverride(args: any)
		if type(args) ~= "table" then
			error("DevBridge Override: expected a table", 0)
		end
		local move = args.Move
		if typeof(move) == "Vector3" then
			local flat = Vector3.new(move.X, 0, move.Z)
			bridge.Override.Move = if flat.Magnitude > 1 then flat.Unit else flat
		elseif move == false then
			bridge.Override.Move = nil
		end
		if type(args.Squid) == "boolean" then
			bridge.Override.Squid = args.Squid
		elseif args.Squid == "clear" then
			bridge.Override.Squid = nil
		end
	end

	local function onInvoke(command: string, args: any): any
		if command == "State" then
			return snapshot()
		elseif command == "Override" then
			applyOverride(args)
			return true
		elseif command == "Clear" then
			bridge.Override = {}
			bridge.PendingJumps = 0
			return true
		elseif command == "Jump" then
			bridge.PendingJumps += if type(args) == "number" then math.clamp(math.floor(args), 1, 10) else 1
			return true
		elseif command == "TraceStart" then
			table.clear(entries)
			table.clear(peaks)
			traceStart = os.clock()
			bridge.Tracing = true
			return true
		elseif command == "TraceRead" then
			if type(args) == "table" and args.Stop == true then
				bridge.Tracing = false
			end
			return { Entries = table.clone(entries), Peaks = table.clone(peaks), Duration = os.clock() - traceStart }
		end
		local extra = if commands ~= nil then commands[command] else nil
		if extra ~= nil then
			return extra(args)
		end
		error("MovementController.DevBridge: unknown command " .. tostring(command), 0)
	end

	local existing = parent:FindFirstChild(Keys.Instances.DevBridge)
	if existing ~= nil and existing:IsA("BindableFunction") then
		existing:Destroy()
	end
	local instance = Instance.new("BindableFunction")
	instance.Name = Keys.Instances.DevBridge
	instance.OnInvoke = onInvoke
	instance.Parent = parent
	bridge.Destroy = function()
		instance:Destroy()
	end
	return bridge
end

return TestHooks
