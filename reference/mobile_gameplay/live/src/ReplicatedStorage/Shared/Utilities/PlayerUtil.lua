--!strict
--[[
	PlayerUtil — race-free player lifecycle hooks.

	Owner: Chat 01. Contract: Documentation/CONTRACTS.md §2 (PlayerUtil).

		maid:Add(PlayerUtil.onPlayerAdded(function(player) ... end))
		maid:Add(PlayerUtil.onPlayerRemoving(function(player) ... end))

	* onPlayerAdded(fn) connects Players.PlayerAdded AND calls fn for every player already in the
	  game (each in its own thread, like event handlers), so code that starts late never misses a
	  player. fn runs at most once per player even if PlayerAdded is still queued for someone
	  already present (deferred events).
	* Neither function yields; both return the connection (disconnect it, or give it to a Maid).
]]

local Players = game:GetService("Players")

local PlayerUtil = {}

type PlayerHandler = (player: Player) -> ()

local function connectAdded(service: any, fn: PlayerHandler): any
	local called: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local function handle(player: Player)
		if called[player] then
			return
		end
		called[player] = true
		fn(player)
	end
	local connection = service.PlayerAdded:Connect(handle)
	for _, player in service:GetPlayers() do
		task.spawn(handle, player)
	end
	return connection
end

local function connectRemoving(service: any, fn: PlayerHandler): any
	return service.PlayerRemoving:Connect(fn)
end

local function notAFunction(fnName: string, fn: any): string
	return string.format("PlayerUtil.%s: fn must be a function (got %s)", fnName, typeof(fn))
end

-- Calls fn(player) for every current and future player. Returns the PlayerAdded connection.
function PlayerUtil.onPlayerAdded(fn: PlayerHandler): RBXScriptConnection
	if type(fn) ~= "function" then
		error(notAFunction("onPlayerAdded", fn), 2)
	end
	return connectAdded(Players, fn)
end

-- Calls fn(player) when a player is leaving. Returns the PlayerRemoving connection.
function PlayerUtil.onPlayerRemoving(fn: PlayerHandler): RBXScriptConnection
	if type(fn) ~= "function" then
		error(notAFunction("onPlayerRemoving", fn), 2)
	end
	return connectRemoving(Players, fn)
end

--[[
	Test seam: the same two functions bound to a stand-in for the Players service (any object with
	PlayerAdded/PlayerRemoving signals and GetPlayers()). Game code never needs this.
]]
function PlayerUtil._withService(service: any)
	return {
		onPlayerAdded = function(fn: PlayerHandler): any
			if type(fn) ~= "function" then
				error(notAFunction("onPlayerAdded", fn), 2)
			end
			return connectAdded(service, fn)
		end,
		onPlayerRemoving = function(fn: PlayerHandler): any
			if type(fn) ~= "function" then
				error(notAFunction("onPlayerRemoving", fn), 2)
			end
			return connectRemoving(service, fn)
		end,
	}
end

return PlayerUtil
