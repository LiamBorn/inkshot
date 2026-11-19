--!strict
--[[
	TestHooks — Studio-only BindableFunction `MapController.DevBridge` for scripted playtests
	(execute_luau on the Client datamodel runs in another VM; invoking this runs in the game VM):

		local bridge = game.Players.LocalPlayer.PlayerScripts.Client.Controllers.MapController.DevBridge
		bridge:Invoke("State")                      -> snapshot (open factor, pins, hover, raster stats, jump)
		bridge:Invoke("Open", true | false | nil)   -> force the map open / closed (nil = follow input)
		bridge:Invoke("Hover", index | nil)         -> force the hovered pin (nil = cursor snapping)
		bridge:Invoke("Select", index)              -> pick a pin through the real path (sends RequestSuperJump);
		                                               (2026-10-11) teammates 1, 2, 3 ... (every one), the base 0
		bridge:Invoke("TraceStart")                 -> record every frame: server state, predicted state,
		                                               movement lock / passive driver, root height, the
		                                               hard-landing weight (movement debug overlay, shown
		                                               while tracing), jump events
		bridge:Invoke("TraceRead", { Stop = true? }) -> { Samples, Events, Duration }
		bridge:Invoke("Close")                      -> (2026-10-16, Teleporting) close the map like its X (latch, peek,
		                                               touch toggle, a forced Open)
		bridge:Invoke("Cursor", Vector2 | nil)      -> (2026-10-16) force the map cursor (screen px with the top inset,
		                                               any device; it drives the look and the snap), nil = the device's
	Never created outside Studio.
	Owner: Chat 13 (private helper of MapController).
]]

local RunService = game:GetService("RunService")

local MAX_SAMPLES = 900
local SAMPLE_PERIOD = 0.1 -- seconds between unchanged trace samples

export type Handlers = {
	State: () -> { [string]: any },
	Open: (open: boolean?) -> (),
	Hover: (index: number?) -> (),
	Select: (index: number) -> boolean,
	Sample: () -> { [string]: any },
	Tracing: (active: boolean) -> (), -- trace started / stopped (e.g. the movement debug overlay)
	Close: (() -> ())?, -- (2026-10-16, Teleporting)
	Cursor: ((position: Vector2?) -> ())?,
}

export type Bridge = {
	Record: (self: Bridge) -> (), -- called every render step
	NoteEvent: (self: Bridge, event: { [string]: any }) -> (),
	Destroy: (self: Bridge) -> (),
}

local TestHooks = {}

function TestHooks.new(parent: Instance, handlers: Handlers): Bridge?
	if not RunService:IsStudio() then
		return nil
	end
	local tracing = false
	local started = os.clock()
	local samples: { { [string]: any } } = {}
	local events: { { [string]: any } } = {}
	local lastKey = ""
	local lastAt = -math.huge

	local bindable = Instance.new("BindableFunction")
	bindable.Name = "DevBridge"
	bindable.OnInvoke = function(command: any, argument: any): any
		if command == "State" then
			return handlers.State()
		elseif command == "Open" then
			handlers.Open(if type(argument) == "boolean" then argument else nil)
			return true
		elseif command == "Hover" then
			handlers.Hover(if type(argument) == "number" then argument else nil)
			return true
		elseif command == "Select" then
			if type(argument) ~= "number" then
				error("DevBridge Select: expected a pin index", 0)
			end
			return handlers.Select(argument)
		elseif command == "TraceStart" then
			tracing = true
			started = os.clock()
			table.clear(samples)
			table.clear(events)
			handlers.Tracing(true)
			return true
		elseif command == "TraceRead" then
			if type(argument) == "table" and argument.Stop == true and tracing then
				tracing = false
				handlers.Tracing(false)
			end
			return { Samples = table.clone(samples), Events = table.clone(events), Duration = os.clock() - started }
		elseif command == "Close" and handlers.Close ~= nil then
			local close = handlers.Close :: () -> ()
			close()
			return true
		elseif command == "Cursor" and handlers.Cursor ~= nil then
			local setCursor = handlers.Cursor :: (Vector2?) -> ()
			setCursor(if typeof(argument) == "Vector2" then argument else nil)
			return true
		end
		error("DevBridge: unknown command " .. tostring(command), 0)
	end
	bindable.Parent = parent

	local bridge: Bridge = {
		Record = function(_self: Bridge)
			if not tracing or #samples >= MAX_SAMPLES then
				return
			end
			local sample = handlers.Sample()
			-- keep every change, otherwise one sample per SAMPLE_PERIOD
			local parts: { string } = {}
			for key, value in sample do
				if key ~= "Y" then
					table.insert(parts, key .. "=" .. tostring(value))
				end
			end
			table.sort(parts)
			local key = table.concat(parts, ";")
			local now = os.clock()
			if key == lastKey and now - lastAt < SAMPLE_PERIOD then
				return
			end
			lastKey, lastAt = key, now
			sample.T = math.floor((now - started) * 1000 + 0.5) / 1000
			table.insert(samples, sample)
		end,
		NoteEvent = function(_self: Bridge, event: { [string]: any })
			if tracing then
				local entry = table.clone(event)
				entry.T = os.clock() - started
				table.insert(events, entry)
			end
		end,
		Destroy = function(_self: Bridge)
			bindable:Destroy()
		end,
	}
	return bridge
end

return TestHooks
