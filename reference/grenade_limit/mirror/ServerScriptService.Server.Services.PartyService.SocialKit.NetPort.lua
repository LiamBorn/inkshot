--!strict
--[[
	NetPort — the one adapter between the social services and Shared/Networking/Net (Chat 01).

	Services register their client messages and send their updates through a NetPort, never through
	Net directly, so specs can drive them with a fake port (Tests/Social/Fakes/SocialFakes) or with
	an isolated Net endpoint (Net._createServer). Per CONTRACTS.md §3 every message gets a Schema
	validator (Net.Server.SetValidator) and exactly one handler (Net.Server.On): Net enforces "table
	payload" -> per-player rate limit -> schema before the handler runs and reports failures to
	SecurityService ("Net.<Reason>"). Handlers still validate game state (and, defensively, the
	payload again). Handler errors are logged, never rethrown into Net; send failures are logged.
	Owner: Chat 21.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Net = require(ReplicatedStorage.Shared.Networking.Net)

export type Handler = (player: Player, payload: any) -> ()
export type Validator = (payload: any) -> (boolean, string?)
export type Connection = { Connected: boolean, Disconnect: (self: any) -> () }

export type NetPort = {
	-- Registers the validator (if any) and the single handler for a ClientToServer message.
	On: (self: NetPort, name: string, handler: Handler, validator: Validator?) -> Connection,
	Fire: (self: NetPort, name: string, player: Player, payload: any) -> (),
	FireList: (self: NetPort, name: string, players: { Player }, payload: any) -> (),
}

local NetPort = {}

--[[
	Wraps a Net server endpoint: the live `Net.Server`, or an isolated `Net._createServer(...)`
	endpoint in specs.
]]
function NetPort.fromServer(server: Net.ServerApi, log: Log.Logger?): NetPort
	local logger = log or Log.new("NetPort")
	local port = {}

	function port.On(_self: NetPort, name: string, handler: Handler, validator: Validator?): Connection
		if validator ~= nil then
			server.SetValidator(name, validator)
		end
		return server.On(name, function(player: Player, payload: any)
			local ok, err = xpcall(handler :: any, debug.traceback, player, payload)
			if not ok then
				logger:Error("%s handler failed: %s", name, tostring(err))
			end
		end)
	end

	function port.Fire(_self: NetPort, name: string, player: Player, payload: any)
		local ok, err = pcall(server.Fire, name, player, payload)
		if not ok then
			logger:Warn("Fire %s failed: %s", name, tostring(err))
		end
	end

	function port.FireList(_self: NetPort, name: string, players: { Player }, payload: any)
		if #players == 0 then
			return
		end
		local ok, err = pcall(server.FireList, name, players, payload)
		if not ok then
			logger:Warn("FireList %s failed: %s", name, tostring(err))
		end
	end

	return port :: any
end

-- The production port: the booted Net.Server (Bootstrap calls Net.Server.Init() before Loader.Load).
function NetPort.live(log: Log.Logger?): NetPort
	return NetPort.fromServer(Net.Server, log)
end

return NetPort
